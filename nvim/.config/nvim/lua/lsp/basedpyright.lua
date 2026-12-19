vim.lsp.config("basedpyright", {
	settings = {
		basedpyright = {
			-- ruff owns import sorting
			disableOrganizeImports = true,
			analysis = {
				-- the default "recommended" is very noisy; ruff already covers lint
				typeCheckingMode = "standard",
			},
		},
	},
})
