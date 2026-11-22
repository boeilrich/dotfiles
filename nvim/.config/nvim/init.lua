vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("core.options")
require("core.autocommands")
require("core.keymap")

-- load the lazy.nvim plugin manager
require("core.lazy")

require("lsp")
