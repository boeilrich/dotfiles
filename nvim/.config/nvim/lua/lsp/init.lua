vim.diagnostic.config({
	virtual_text = {
		current_line = true,
		prefix = "●",
	},
	severity_sort = true,
	-- also read by the statusline
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.INFO] = "",
			[vim.diagnostic.severity.HINT] = "󰌵",
		},
	},
	underline = true,
	update_in_insert = false,
})

-- merged at client start so blink.cmp stays lazy; pcall: a broken blink build must not break LSP
vim.lsp.config("*", {
	before_init = function(params)
		local ok, blink = pcall(require, "blink.cmp")
		if ok then
			params.capabilities = blink.get_lsp_capabilities(params.capabilities)
		end
	end,
})

require("lsp.clangd")
require("lsp.rust_analyzer")
require("lsp.lua_ls")
require("lsp.basedpyright")
require("lsp.ruff")
require("lsp.ts_ls")
require("lsp.bashls")
require("lsp.taplo")
require("lsp.neocmake")

vim.lsp.enable({
	"clangd",
	"rust_analyzer",
	"lua_ls",
	"glsl_analyzer",
	"slangd", -- hlsl
	"basedpyright",
	"ruff",
	"ts_ls",
	"biome", -- only attaches in projects with a biome config
	"bashls",
	"taplo",
	"neocmake",
})
