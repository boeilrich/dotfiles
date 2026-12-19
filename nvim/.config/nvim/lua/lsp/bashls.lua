vim.lsp.config("bashls", {
	-- zsh is not in the default list; shellcheck does not support it, so zsh files get no lint
	filetypes = { "bash", "sh", "zsh" },
})
