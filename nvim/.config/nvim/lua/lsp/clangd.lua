vim.lsp.config("clangd", {
	cmd = {
		"clangd",
		"--clang-tidy",
		"--completion-style=detailed",
		"--pch-storage=memory",
		"--query-driver=/usr/bin/*",
		"-j=" .. vim.uv.available_parallelism(),
	},
})
