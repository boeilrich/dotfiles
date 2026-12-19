vim.lsp.config("neocmake", {
	init_options = {
		-- only checks line length and command case, which gersemi formats; syntax errors still show
		lint = { enable = false },
	},
})
