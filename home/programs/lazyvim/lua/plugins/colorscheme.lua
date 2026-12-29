-- Phosphor, the retro rice's colorscheme. colors/phosphor.lua is generated from the
-- desktop palette by home/desktop/nvim.nix; without it LazyVim falls back to habamax.
return {
  { "LazyVim/LazyVim", opts = { colorscheme = "phosphor" } },

  -- Mode blocks in reverse video and no powerline arrows, like the shell's bar.
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      local p = vim.g.phosphor
      if not p or vim.g.colors_name ~= "phosphor" then
        return
      end
      local function mode(color)
        return {
          a = { fg = p.panel, bg = color, gui = "bold" },
          b = { fg = p.fg, bg = p.panel },
          c = { fg = p.mid, bg = p.panel },
        }
      end
      local idle = { fg = p.dim, bg = p.panel }
      opts.options = opts.options or {}
      opts.options.theme = {
        normal = mode(p.fg),
        insert = mode(p.hot),
        visual = mode(p.mid),
        replace = mode(p.alert),
        command = mode(p.hot),
        terminal = mode(p.fg),
        inactive = { a = idle, b = idle, c = idle },
      }
      opts.options.section_separators = { left = "", right = "" }
      opts.options.component_separators = { left = "", right = "" }
    end,
  },

  {
    "folke/snacks.nvim",
    opts = {
      dashboard = {
        preset = {
          header = [[
 _   ___     _____ __  __
| \ | \ \   / /_ _|  \/  |
|  \| |\ \ / / | || |\/| |
| |\  | \ V /  | || |  | |
|_| \_|  \_/  |___|_|  |_|

PHOSPHOR TERMINAL  //  READY.]],
        },
      },
    },
  },
}
