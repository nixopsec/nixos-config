# NixOS configuration for xpert, one file per area of the system.
# The user side (packages, programs, the niri desktop) is home-manager, in ../home.
{
  imports = [
    ./hardware-configuration.nix
    ./boot.nix
    ./hardware.nix
    ./fingerprint.nix
    ./networking.nix
    ./desktop.nix
    ./audio.nix
    ./users.nix
    ./nix.nix
    ./packages.nix
    ./retro.nix
  ];

  networking.hostName = "xpert";
  time.timeZone = "Asia/Almaty";
  i18n.defaultLocale = "en_US.UTF-8";

  # The NixOS release this machine was first installed with, not the one it runs.
  # Leave it as is unless the release notes say otherwise.
  system.stateVersion = "26.05";
}
