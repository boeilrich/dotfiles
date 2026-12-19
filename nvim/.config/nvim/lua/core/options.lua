-- Line numbers
vim.opt.number = true
vim.opt.relativenumber = true

-- Indentation
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

-- Search
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.incsearch = true

-- UI
vim.opt.showmode = false
vim.opt.signcolumn = "yes"
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.cursorline = true
vim.opt.wrap = false
vim.opt.breakindent = true
vim.opt.inccommand = "split"
vim.opt.confirm = true
vim.opt.list = true
vim.opt.listchars = { trail = "·", tab = "  " }
vim.opt.winborder = "single"

-- Scrolloff
vim.opt.scrolloff = 6
vim.opt.sidescrolloff = 6

-- Files
vim.opt.swapfile = false
vim.opt.undofile = true
vim.opt.undodir = vim.fn.stdpath("cache") .. "/undo"

-- disable neovim providers
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0

-- Filetypes nvim does not know
vim.filetype.add({ extension = { hlsli = "hlsl" } })

-- Misc
vim.opt.updatetime = 250
vim.opt.timeoutlen = 300
vim.g.loaded_matchit = 1
vim.g.loaded_matchparen = 1
vim.opt.mouse = ""
vim.opt.clipboard = "unnamedplus"
