# Nix itself: settings, garbage collection, and nh for rebuilding.
#
# There's deliberately no system.autoUpgrade: without a flake set it builds the
# stale copy in /etc/nixos, not this repo. Update by hand:
#   nix flake update && nh os switch
{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      "wardar"
    ];
    # The 1 MiB default makes large downloads stall; more parallel jobs help with the many small paths.
    download-buffer-size = 536870912; # 512 MiB
    max-substitution-jobs = 32;
    # Keep build inputs, like the Android Studio / IDEA tarballs, through the daily GC
    # so a rebuild doesn't fetch them again from their (slow) upstream servers.
    keep-outputs = true;
  };

  nix.gc = {
    automatic = true;
    dates = "daily";
    options = "--delete-older-than 10d";
  };
  # Deduplicating on every store write slows down big downloads; do it weekly instead.
  nix.optimise.automatic = true;

  nixpkgs.config.allowUnfree = true;

  # `nh os switch` builds this repo.
  programs.nh = {
    enable = true;
    flake = "/home/wardar/projects/nixos-config";
  };
}
