{ config, lib, ... }:

let
  p = config.retro.palette;
in
{
  # Neovim's colours come from the same palette as the rest of the rice.
  # LazyVim selects the scheme in home/programs/lazyvim/lua/plugins/colorscheme.lua.
  xdg.configFile."nvim/colors/phosphor.lua".text = ''
    dofile("${./retro/phosphor.lua}")(${lib.generators.toLua { } (removeAttrs p [ "cursor" ])})
  '';
}
