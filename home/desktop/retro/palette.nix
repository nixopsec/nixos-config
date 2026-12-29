# Phosphor palettes for the retro rice. Every colour in the niri session
# (shell, borders, terminal, animations) comes from one of these.
#
# `ansi` is the terminal's 16 colours: shades of the one phosphor, the way a
# monochrome tube shows colour, except red, which stays an alert hue so
# errors still stand out.
{
  amber = {
    bg = "#0c0700"; # tube glass, powered off
    panel = "#140c01"; # popups and bar
    dim = "#5c3a00"; # inactive / empty
    mid = "#a86f00"; # secondary text
    fg = "#ffb000"; # phosphor
    hot = "#ffdc96"; # overdriven phosphor
    alert = "#ff4d1a";
    cursor = "Bibata-Original-Amber";
    ansi = [
      "#24170a" # black
      "#ff4d1a" # red
      "#d18f00" # green
      "#ffb000" # yellow
      "#b87a12" # blue
      "#e09a2a" # magenta
      "#ffc24d" # cyan
      "#f2a900" # white
      "#5c3a00" # bright black
      "#ff7a4d" # bright red
      "#ffbe33" # bright green
      "#ffd27a" # bright yellow
      "#d99a2b" # bright blue
      "#ffbf66" # bright magenta
      "#ffe0a8" # bright cyan
      "#ffdc96" # bright white
    ];
  };

  green = {
    bg = "#010a03";
    panel = "#03130a";
    dim = "#0f5a25";
    mid = "#1fa847";
    fg = "#33ff66";
    hot = "#c4ffd2";
    alert = "#e8ff4a";
    cursor = "Bibata-Original-Classic";
    ansi = [
      "#06200e"
      "#e8ff4a"
      "#22c752"
      "#33ff66"
      "#1fa847"
      "#2ee860"
      "#66ff99"
      "#2ef25f"
      "#0f5a25"
      "#f2ff8a"
      "#66ff8f"
      "#99ffb3"
      "#4dd977"
      "#80ffa0"
      "#b3ffcc"
      "#c4ffd2"
    ];
  };
}
