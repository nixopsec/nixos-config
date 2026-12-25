{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  buildGo126Module,
  buildGo127Module,
  fetchNpmDeps,
  npmHooks,
  nodejs,
  python3,
  pkg-config,
  wrapGAppsHook3,
  gtk3,
  webkitgtk_4_1,
  json-glib,
  glib,
  glib-networking,
  gst_all_1,
  mihomo,
  qemu_kvm,
  openssh,
  gitMinimal,
  iproute2,
  procps,
  xdg-utils,
  libnotify,
  zenity,
}:

let
  version = "0.2.6";

  src = fetchFromGitHub {
    owner = "Lee-xeo";
    repo = "Claude-Cage";
    tag = "v${version}";
    hash = "sha256-X2bPOQGqvtf1+gz3fE6KrbatSfXGb0z2yLsG8nE8cQk=";
  };

  goArch = stdenv.hostPlatform.go.GOARCH;
  # Lima's names for the guest architecture and its QEMU.
  guestArch =
    {
      amd64 = "x86_64";
      arm64 = "aarch64";
    }
    .${goArch};
  qemuSystemVar = "QEMU_SYSTEM_${lib.toUpper guestArch}";

  # The proxy core upstream ships in the SSH cloud deployment kit. It runs on
  # the remote (non-NixOS) server, so it is the exact static binary pinned in
  # packaging/proxy-core.json, not a Nix build.
  cloudMihomoVersion = "1.19.33";
  cloudMihomo =
    let
      asset =
        {
          amd64 = {
            file = "mihomo-linux-amd64-compatible";
            sha256 = "386508bfb1c72c43b6a0eda73708ecdce82546581b0ebcb16366c53757c622b6";
          };
          arm64 = {
            file = "mihomo-linux-arm64";
            sha256 = "ba408b317080ee265c46cb923a50018c1b82cbd708551cdd46a1e3e307396187";
          };
        }
        .${goArch};
    in
    fetchurl {
      url = "https://github.com/MetaCubeX/mihomo/releases/download/v${cloudMihomoVersion}/${asset.file}-v${cloudMihomoVersion}.gz";
      inherit (asset) sha256;
    };

  # Workbench UI (React + Vite). go:embed picks it up from
  # internal/workbench/web.
  ui = stdenv.mkDerivation {
    pname = "claude-cage-ui";
    inherit version src;

    npmDeps = fetchNpmDeps {
      name = "claude-cage-ui-${version}-npm-deps";
      src = "${src}/ui";
      hash = "sha256-Gui540Z+4gn3rGOoEER63tYizxzQwuO9N693AA/FRE8=";
    };
    npmRoot = "ui";

    nativeBuildInputs = [
      nodejs
      npmHooks.npmConfigHook
      python3
    ];

    # The noVNC patch is a stdlib-only Python script; run it without uv.
    postPatch = ''
      substituteInPlace ui/scripts/prepare-vnc.mjs \
        --replace-fail '"uv",' '"python3",' \
        --replace-fail '["run", "python", "../internal/cage/novnc-patch.py"' '["../internal/cage/novnc-patch.py"'
    '';

    buildPhase = ''
      runHook preBuild
      npm --prefix ui run build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      cp -r internal/workbench/web $out
      runHook postInstall
    '';
  };

  # Tailscale helper that Cage installs into the guest on request. It is its
  # own Go module so Tailscale's dependency graph stays out of Cage.
  tailnet = buildGo127Module {
    pname = "cage-tailnet";
    inherit version src;
    modRoot = "tools/tailnet";
    vendorHash = "sha256-LKxrAa7uaNz1jtUxcI+QKEdSqbW4lnHV9HxrgHnl8G4=";

    env.CGO_ENABLED = 0;

    # Cage embeds both guest architectures.
    buildPhase = ''
      runHook preBuild
      for arch in amd64 arm64; do
        GOOS=linux GOARCH=$arch go build -ldflags "-s -w -buildid=" \
          -o "$NIX_BUILD_TOP/tailnet/cage-tailnet-linux-$arch" .
      done
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      cp -r "$NIX_BUILD_TOP/tailnet" $out
      runHook postInstall
    '';
    doCheck = false;
  };

  runtimePrefix = lib.makeBinPath [
    qemu_kvm
    openssh
  ];
  runtimeSuffix = lib.makeBinPath [
    gitMinimal
    iproute2
    procps
    glib # gio, gsettings
    xdg-utils
    libnotify
    zenity
  ];

  # The Go backend, with Lima, the web UI and the guest helpers embedded.
  backend = buildGo126Module {
    pname = "claude-cage-backend";
    inherit version src;
    vendorHash = "sha256-XMoh/0EtMRUL6wn5HAgHjoeRTvy9BMTL+Rkd2A5BXAw=";

    subPackages = [ "cmd/cage" ];

    # As the Makefile: Linux builds without cgo, yq without unused formats.
    env.CGO_ENABLED = 0;
    tags = [
      "yq_noxml"
      "yq_nolua"
      "yq_noini"
      "yq_nohcl"
      "yq_notoml"
      "yq_noprops"
      "yq_nocsv"
      "yq_nouri"
      "yq_nobase64"
      "yq_nosh"
      "yq_noshell"
    ];
    ldflags = [
      "-s"
      "-w"
      "-X github.com/Lee-xeo/Claude-Cage/internal/version.Version=${version}"
      "-X main.nixRuntimePrefix=${runtimePrefix}"
      "-X main.nixRuntimeSuffix=${runtimeSuffix}"
      "-X main.nixQemuSystemVar=${qemuSystemVar}"
      "-X main.nixQemuSystem=${qemu_kvm}/bin/qemu-system-${guestArch}"
    ];

    postPatch = ''
      cp ${./nixos_runtime.go} cmd/cage/nixos_runtime.go

      # The workbench only trusts an ssh client in root-owned system dirs.
      # Add this package's OpenSSH after the usual NixOS profile.
      substituteInPlace internal/workbench/platform_unix.go \
        --replace-fail '"/run/current-system/profile/bin"}' \
                       '"/run/current-system/profile/bin", "${openssh}/bin"}'
    '';

    # `make assets` and `make tailnet-assets`, from prebuilt inputs.
    preBuild = ''
      rm -rf internal/workbench/web
      cp -r ${ui} internal/workbench/web
      chmod -R u+w internal/workbench/web

      lima_version=$(tr -d '\r\n' < internal/limaembed/lima-version)
      ldflags+=("-X" "github.com/lima-vm/lima/v2/pkg/version.Version=$lima_version")

      assets=internal/limaembed/assets
      GOOS=linux GOARCH=${goArch} go build \
        -ldflags "-s -w -buildid= -X github.com/lima-vm/lima/v2/pkg/version.Version=$lima_version" \
        -o $assets/lima-guestagent.Linux-${guestArch} \
        github.com/lima-vm/lima/v2/cmd/lima-guestagent
      gzip -9 -n -f $assets/lima-guestagent.Linux-${guestArch}
      rm -rf $assets/templates
      cp -R third_party/lima/templates $assets/templates

      for arch in amd64 arm64; do
        gzip -9 -n -c ${tailnet}/cage-tailnet-linux-$arch \
          > internal/tailnetassets/assets/cage-tailnet-linux-$arch.gz
      done
    '';

    # The vendor derivation only needs `go mod vendor`.
    overrideModAttrs = _: _: {
      postPatch = "";
      preBuild = "";
    };

    # Many tests start VMs, use the network or expect a Debian host.
    doCheck = false;
  };
in
stdenv.mkDerivation {
  pname = "claude-cage";
  inherit version src;

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook3
    python3
  ];

  buildInputs = [
    gtk3
    webkitgtk_4_1
    json-glib
    glib-networking
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
  ];

  postPatch = ''
    substituteInPlace packaging/linux/io.github.lee_xeo.Cage.desktop \
      --replace-fail 'Exec=/usr/bin/cage-desktop' 'Exec=cage-desktop'
  '';

  buildPhase = ''
    runHook preBuild

    # Upstream adds -Werror; newer GTK/WebKit headers shouldn't break the build.
    $CC -std=c11 -O2 -Wall -Wextra -Wno-deprecated-declarations \
      '-DCAGE_VERSION="${version}"' desktop/linux/cage-desktop.c \
      $(pkg-config --cflags --libs gtk+-3.0 webkit2gtk-4.1 json-glib-1.0) -lm \
      -o cage-desktop

    # SSH deployment kit, as scripts/bundle-cloud-kit.mjs lays it out.
    kit=$NIX_BUILD_TOP/cloud-kit
    mkdir -p $kit/deploy/cloud $kit/internal/cage
    gzip -9 -n -c ${backend}/bin/cage > $kit/cage.gz
    cp ${cloudMihomo} $kit/mihomo.gz
    cp deploy/cloud/{Dockerfile.guest,restore-apt-sources.sh,build-guest.sh} $kit/deploy/cloud/
    cp internal/cage/{apt-lock.sh,apt-bootstrap.sh} $kit/internal/cage/
    cp deploy/cloud/{cage-server.service,cage-container-engine.service} $kit/
    chmod -R u+w,go+rX,go-w $kit
    python3 -I -c '
    import json, sys
    arch = sys.argv[1]
    artifacts = json.load(open("deploy/cloud/runtime-artifacts.json"))["artifacts"][arch]
    print("\n".join(" ".join((a["sha256"], a["file"], a["url"])) for a in artifacts))
    ' ${goArch} > $kit/engine-downloads
    tar --sort=name --mtime=@1 --owner=0 --group=0 --numeric-owner \
      -cf cloud-linux-${goArch}.tar -C $kit .

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    lib=$out/lib/claude-cage
    install -Dm755 ${backend}/bin/cage $lib/cage
    install -Dm755 cage-desktop $lib/cage-desktop
    ln -s ${lib.getExe mihomo} $lib/mihomo
    install -Dm644 cloud-linux-${goArch}.tar $lib/cloud-linux-${goArch}.tar
    sha256sum cloud-linux-${goArch}.tar | cut -d' ' -f1 > $lib/cloud-linux-${goArch}.tar.sha256
    printf '%s\n' ${version} > $lib/VERSION

    # /usr/bin/cage is already the Wayland compositor's name.
    mkdir -p $out/bin
    ln -s $lib/cage $out/bin/claude-cage
    ln -s $lib/cage-desktop $out/bin/cage-desktop

    install -Dm644 packaging/linux/io.github.lee_xeo.Cage.desktop \
      -t $out/share/applications
    install -Dm644 logo.png \
      $out/share/icons/hicolor/512x512/apps/io.github.lee_xeo.Cage.png
    install -Dm644 LICENSE NOTICE THIRD_PARTY_LICENSES -t $out/share/licenses/claude-cage
    install -Dm644 docs/linux.md $out/share/doc/claude-cage/README.md

    runHook postInstall
  '';

  # Only the window needs the GTK/WebKit environment. Its wrapper stays in
  # lib/claude-cage, so the real binary still finds `cage` beside
  # /proc/self/exe.
  dontWrapGApps = true;
  postFixup = ''
    wrapGApp $out/lib/claude-cage/cage-desktop
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/cage-desktop --self-test
    $out/bin/cage-desktop --version | grep -qx 'Cage ${version}'
    $out/bin/claude-cage version | grep -qx '${version}'
    $out/bin/claude-cage verify-web-assets
    $out/bin/claude-cage verify-vm-assets
    $out/lib/claude-cage/mihomo -v >/dev/null
    runHook postInstallCheck
  '';

  passthru = {
    inherit
      ui
      tailnet
      backend
      cloudMihomo
      ;
  };

  meta = {
    description = "Isolated Claude Code workspace in a local Debian VM, with a GTK/WebKit desktop";
    homepage = "https://github.com/Lee-xeo/Claude-Cage";
    changelog = "https://github.com/Lee-xeo/Claude-Cage/releases/tag/v${version}";
    license = with lib.licenses; [
      mit
      gpl3Only # bundled mihomo
    ];
    mainProgram = "claude-cage";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # cloud kit's mihomo, which runs on the remote server
    ];
  };
}
