# ly on the text console, starting niri. Their looks are the retro rice:
# retro.nix for ly and boot, ../home/desktop for the niri session.
{
  services.displayManager.ly.enable = true;
  programs.niri.enable = true;

  services.xserver = {
    enable = true;
    xkb = {
      layout = "us";
      variant = "";
    };
  };
}
