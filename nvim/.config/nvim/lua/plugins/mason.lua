return {
	-- must load at startup: it puts mason/bin on PATH and nvim-lspconfig ships the default server configs
	{ "mason-org/mason.nvim", lazy = false, opts = { ui = { backdrop = 100 } } },
	{ "neovim/nvim-lspconfig", lazy = false },
	{
		"mason-org/mason-lspconfig.nvim",
		event = "VeryLazy", -- install-only, not needed before the first server starts
		dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
		opts = {
			automatic_enable = false,
			ensure_installed = {
				"lua_ls",
				"glsl_analyzer",
				"slangd",
				"basedpyright",
				"ruff",
				"ts_ls",
				"biome",
				"bashls",
				"taplo",
				"neocmake",
			},
		},
	},
}
