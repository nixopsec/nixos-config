{ pkgs, ... }:
{
  users.users.wardar = {
    isNormalUser = true;
    description = "wardar";
    extraGroups = [
      "networkmanager"
      "wheel"
      "audio"
      "input"
    ];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFC2JBoDVXjB4h/QQddvR0yIcL9zzOrGt+SQXZslZsX3 root@server"
    ];
  };

  programs.zsh.enable = true;
}
