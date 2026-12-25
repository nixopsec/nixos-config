# claude-cage

[Claude Cage](https://github.com/Lee-xeo/Claude-Cage) v0.2.6, built from
source with no FHS environment. It's installed from `configuration.nix` with
`pkgs.callPackage ./pkgs/claude-cage { }`.

Run `cage-desktop` (also in the app menu as **Cage**) or `claude-cage` for the
CLI. The upstream docs call the CLI `cage`, but nixpkgs' `cage` is the Wayland
kiosk compositor, so here it's `claude-cage`, as in upstream's .deb.

## What's built

| Part | How |
| --- | --- |
| `cage` backend (Go, Lima embedded) | `buildGo126Module`, `CGO_ENABLED=0`, same tags and ldflags as the Makefile |
| Lima guest agent and templates | built in the backend's `preBuild`, embedded as `make assets` does |
| Workbench UI (React/Vite, noVNC patch) | `fetchNpmDeps` + `npm run build`; the noVNC patch runs with `python3` instead of `uv` |
| Tailscale guest helper (amd64 + arm64) | `buildGo127Module` on `tools/tailnet`, embedded as `make tailnet-assets` does |
| `cage-desktop` (GTK 3 + WebKitGTK 4.1) | compiled from `desktop/linux/cage-desktop.c` and wrapped with `wrapGApp` |
| Proxy core | nixpkgs `mihomo`, linked next to `cage` |
| SSH cloud deploy kit | same layout as `scripts/bundle-cloud-kit.mjs`; its mihomo is the pinned upstream static binary, because it runs on the remote server |

## How it avoids FHS

- Cage and Lima look up `qemu-system-*`, `qemu-img` and `ssh` on `PATH`, and
  look for UEFI firmware in `<qemu prefix>/share/qemu/edk2-*-code.fd`, which
  nixpkgs' QEMU ships. `nixos_runtime.go` is added to `cmd/cage`. At startup it
  puts `qemu_kvm` and `openssh` first on `PATH` and git, iproute2, procps,
  glib, xdg-utils, libnotify and zenity last, and it sets `QEMU_SYSTEM_X86_64`
  unless that's already set. This is compiled into the binary instead of done
  with a shell wrapper, because Cage re-executes itself and `install-cli`
  symlinks the real binary, and both would skip a wrapper.
- The workbench only trusts an ssh client in root-owned system directories.
  Upstream already checks `/run/current-system/sw/bin`; this package also adds
  its own OpenSSH store path.
- `cage-desktop` finds its backend next to `/proc/self/exe`. `wrapGApp` keeps
  `.cage-desktop-wrapped` in `lib/claude-cage`, so this still works.

## Differences from the .deb

- `claude-cage update` refuses to run, because it only updates a dpkg install.
  Update by bumping the package (see below).
- `claude-cage install-cli` links `~/.local/bin/cage` to a store path. That link
  breaks after an upgrade and garbage collection, so use `claude-cage` instead.
- The local proxy core is nixpkgs' mihomo. Upstream pins 1.19.33 but doesn't
  check the version.

## Updating to a new release

1. Change `version` in `default.nix`.
2. Set `src.hash`, `npmDeps.hash` and both `vendorHash`es to `lib.fakeHash`.
   Build, then paste in the hash each error reports.
3. Update the cloud kit's mihomo pin (`cloudMihomoVersion` and the `sha256`s)
   from that tag's `packaging/proxy-core.json`.
4. If the build breaks, compare `Makefile`, `scripts/build-linux.sh` and
   `scripts/bundle-cloud-kit.mjs` with the previous tag. Also check the
   `--replace-fail` strings in `default.nix`, since upstream edits
   `ui/scripts/prepare-vnc.mjs`.
