# Edgerunners-style live call subtitles for AyuGram (~/projects/CyberCalls).
# Runs as a systemd user service with the graphical session: `journalctl --user -u cybercalls -f`
{ inputs, ... }:
{
  imports = [ inputs.cybercalls.homeManagerModules.default ];

  services.cybercalls = {
    enable = true;
    # Optional, same keys as ~/.config/cybercalls/config.toml (see the CyberCalls README):
    # settings = {
    #   my_name = "frantix";
    #   overlay.box_size = 96.0;
    # };
  };
}
