{ config, lib, ... }:

let
  p = config.retro.palette;

  # "#ffb000" -> "vec3(1.000000, 0.690196, 0.000000)"
  vec3 =
    hex:
    let
      channel = i: toString (lib.fromHexString (builtins.substring i 2 hex) / 255.0);
    in
    "vec3(${channel 1}, ${channel 3}, ${channel 5})";

  easeOutQuint = [
    "cubic-bezier"
    0.23
    1
    0.32
    1
  ];
  # Hyprland's built-in "default" bezier.
  hyprDefault = [
    "cubic-bezier"
    0
    0.75
    0.15
    1
  ];

  # Windows open like a CRT warming up: a bright beam draws across the middle,
  # then the picture rolls open from it.
  crtOn = ''
    vec4 open_color(vec3 coords_geo, vec3 size_geo) {
        float p = niri_clamped_progress;
        float sweep = smoothstep(0.0, 0.3, p);
        float roll = smoothstep(0.25, 1.0, p);

        vec2 c = coords_geo.xy - vec2(0.5);
        float half_w = 0.5 * sweep;
        float half_h = max(1.5 / size_geo.y, 0.5 * roll);
        if (abs(c.x) > half_w || abs(c.y) > half_h)
            return vec4(0.0);

        vec2 uv = vec2(coords_geo.x, 0.5 + c.y * 0.5 / half_h);
        vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
        float beam = (1.0 - roll) * (1.0 - roll);
        return mix(color, vec4(${vec3 p.hot}, 1.0), beam);
    }
  '';

  # And close like one switched off: the picture collapses into a line,
  # the line into a dot, and the dot fades.
  crtOff = ''
    vec4 close_color(vec3 coords_geo, vec3 size_geo) {
        float p = niri_clamped_progress;
        float collapse = smoothstep(0.0, 0.5, p);
        float shrink = smoothstep(0.45, 0.85, p);
        float fade = 1.0 - smoothstep(0.8, 1.0, p);

        vec2 c = coords_geo.xy - vec2(0.5);
        float half_h = max(1.5 / size_geo.y, 0.5 * (1.0 - collapse));
        float half_w = max(2.0 / size_geo.x, 0.5 * (1.0 - shrink));
        if (abs(c.x) > half_w || abs(c.y) > half_h)
            return vec4(0.0);

        vec2 uv = vec2(coords_geo.x, 0.5 + c.y * 0.5 / half_h);
        vec4 color = texture2D(niri_tex, (niri_geo_to_tex * vec3(uv, 1.0)).st);
        return mix(color, vec4(${vec3 p.hot}, 1.0), collapse * collapse) * fade;
    }
  '';
in
{
  wayland.windowManager.niri.settings = {
    layout = {
      gaps = 14;
      # Transparent so the wallpaper in the backdrop (layer rule below) shows through.
      background-color = "transparent";

      focus-ring.off = { };

      # Sharp phosphor outlines; the focused window glows.
      border = {
        width = 2;
        active-color = p.fg;
        inactive-color = p.dim;
        urgent-color = p.alert;
      };

      shadow = {
        on = { };
        softness = 28;
        spread = 2;
        offset._props = {
          x = 0;
          y = 0;
        };
        color = "${p.fg}66";
        inactive-color = "#00000099";
      };
    };

    overview = {
      backdrop-color = p.bg;
      workspace-shadow.color = "${p.fg}33";
    };

    _children = [
      {
        window-rule = {
          geometry-corner-radius = 0;
          clip-to-geometry = true;
        };
      }
      {
        # The CRT wallpaper stays visible behind the overview.
        layer-rule = {
          match._props.namespace = "^retro-wallpaper$";
          place-within-backdrop = true;
        };
      }
    ];

    animations = {
      window-movement = {
        duration-ms = 479;
        curve = easeOutQuint;
      };
      window-resize = {
        duration-ms = 479;
        curve = easeOutQuint;
      };
      window-open = {
        duration-ms = 420;
        curve = "linear";
        custom-shader = crtOn;
      };
      window-close = {
        duration-ms = 380;
        curve = "linear";
        custom-shader = crtOff;
      };
      workspace-switch = {
        duration-ms = 194;
        curve = hyprDefault;
      };
    };
  };
}
