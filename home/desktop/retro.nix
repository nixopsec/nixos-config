{ config, lib, ... }:

let
  palettes = import ./retro/palette.nix;
in
{
  options.retro = {
    phosphor = lib.mkOption {
      type = lib.types.enum (builtins.attrNames palettes);
      default = "green";
      description = "Phosphor colour of the retro niri session.";
    };

    palette = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      default = palettes.${config.retro.phosphor};
      defaultText = lib.literalExpression "palettes.\${config.retro.phosphor}";
      description = "Colours of the selected phosphor, from retro/palette.nix.";
    };

    terminal = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = [
        "ghostty"
        "--config-file=${config.xdg.configHome}/ghostty/retro"
      ];
      description = "Command that opens the retro terminal.";
    };
  };
}
