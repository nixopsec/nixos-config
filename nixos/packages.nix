{ pkgs, inputs, ... }:
{
  imports = [ inputs.horizon.nixosModules.default ];

  environment.systemPackages = with pkgs; [
    vim
    neovim

    brightnessctl
    pavucontrol
    blueman
    nwg-displays
    usbutils

    unzip
    zip
    oniux
    vscodium
    ayugram-desktop
    inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default
    claude-code
  ];

  programs.horizon.enable = true;

  programs.steam = {
    enable = true;
    protontricks.enable = true;
  };
  hardware.steam-hardware.enable = true;

  nixpkgs.overlays = [ inputs.claude-code.overlays.default ];
  nix.settings = {
    substituters = [ "https://claude-code.cachix.org" ];
    trusted-public-keys = [
      "claude-code.cachix.org-1:YeXf2aNu7UTX8Vwrze0za1WEDS+4DuI2kVeWEE4fsRk="
    ];
  };
}
