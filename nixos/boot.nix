# GRUB on UEFI and the latest kernel. The boot menu theme, the splash and the
# disk unlock screen are in retro.nix.
{ pkgs, ... }:
{
  boot.loader = {
    grub = {
      enable = true;
      device = "nodev"; # "nodev" for UEFI systems
      efiSupport = true;
    };
    efi.canTouchEfiVariables = true;
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
}
