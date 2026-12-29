{
  networking.networkmanager.enable = true;
  networking.wireless.enable = true; # wpa_supplicant

  services.tailscale.enable = true;
  services.openssh.enable = true;

  networking.firewall.enable = false;
}
