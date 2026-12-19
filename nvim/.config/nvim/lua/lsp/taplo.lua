vim.lsp.config("taplo", {
	settings = {
		evenBetterToml = {
			formatter = {
				-- a project's own taplo.toml wins over this
				columnWidth = 120,
			},
		},
	},
})
