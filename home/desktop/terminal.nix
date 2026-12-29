{ config, lib, pkgs, ... }:

let
  p = config.retro.palette;
in
{
  # A ghostty profile for niri, loaded on top of the default config with
  # --config-file (see retro.terminal). Colours are inline so it does not
  # depend on programs.ghostty being enabled.
  xdg.configFile."ghostty/retro".text = ''
    background = ${p.bg}
    foreground = ${p.fg}
    cursor-color = ${p.hot}
    cursor-text = ${p.bg}
    selection-background = ${p.fg}
    selection-foreground = ${p.bg}
    ${lib.concatImapStringsSep "\n" (i: c: "palette = ${toString (i - 1)}=${c}") p.ansi}

    # Glass TTY is a VT220 rendered on a 20px grid: 15pt is exactly that.
    font-family = Glass TTY VT220
    font-size = 15
    custom-shader = ${./retro/crt.glsl}
    window-padding-x = 22
    window-padding-y = 18
    window-padding-color = extend
    cursor-style = block
    cursor-style-blink = true
    background-opacity = 1
  '';

  # The real thing, for when the shader is not enough.
  home.packages = [ pkgs.cool-retro-term ];
}
