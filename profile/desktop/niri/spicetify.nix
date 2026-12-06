{ config, lib, pkgs, ... }:

let
  p = config.retro.palette;

  # spicetify writes colours without the '#'.
  bare = lib.removePrefix "#";

  # "#33ff66" -> [ 51 255 102 ]
  rgb = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 1 3 5 ];
  byte = n: lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString n));
  # The colour `t` of the way from a to b.
  mix =
    a: b: t:
    lib.concatStrings (
      lib.zipListsWith (x: y: byte (builtins.floor (x + (y - x) * t + 0.5))) (rgb a) (rgb b)
    );
in
{
  # Spotify on the tube. The theme lives in retro/spicetify; its colours come
  # from the same palette as the rest of the rice, so switching retro.phosphor
  # re-burns Spotify too. Extensions are picked in modules/programs/spicetify.nix.
  programs.spicetify = {
    theme = {
      name = "phosphor";
      src = ./retro/spicetify;
      extraPkgs = [ pkgs.glasstty-ttf ];
    };

    customColorScheme = {
      # spicetify's own keys, which it swaps in for Spotify's colours.
      text = bare p.fg;
      subtext = bare p.mid;
      main = bare p.bg;
      main-elevated = bare p.panel;
      sidebar = bare p.bg;
      player = bare p.panel;
      card = bare p.panel;
      shadow = "000000";
      highlight = mix p.panel p.fg 0.08;
      highlight-elevated = mix p.panel p.fg 0.14;
      selected-row = bare p.fg;
      button = bare p.fg;
      button-active = bare p.hot;
      button-disabled = bare p.dim;
      tab-active = bare p.dim;
      notification = bare p.panel;
      notification-error = bare p.alert;
      misc = bare p.dim;

      # The raw phosphor ramp, for user.css (--spice-fg, --spice-rgb-fg, ...)
      # and theme.js.
      bg = bare p.bg;
      panel = bare p.panel;
      dim = bare p.dim;
      mid = bare p.mid;
      fg = bare p.fg;
      hot = bare p.hot;
      alert = bare p.alert;
    };
  };
}
