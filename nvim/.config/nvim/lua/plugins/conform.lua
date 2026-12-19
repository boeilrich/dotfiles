return {
	{
		"stevearc/conform.nvim",
		event = "BufWritePre",
		cmd = "ConformInfo",
		keys = {
			{
				"<leader>cf",
				function()
					require("conform").format({ async = true, lsp_format = "fallback" })
				end,
				desc = "Format buffer",
			},
		},
		opts = {
			formatters_by_ft = {
				lua = { "stylua" },
				rust = { "rustfmt" },
				python = { "ruff_organize_imports", "ruff_format" },
				sh = { "shfmt" },
				c = { "clang-format" },
				cpp = { "clang-format" },
			},
			-- anything without a formatter above falls back to the LSP
			format_on_save = function()
				if vim.g.autoformat ~= false then -- :lua vim.g.autoformat = false to disable
					return { timeout_ms = 2000, lsp_format = "fallback" }
				end
			end,
		},
	},
}
