vim.lsp.config("ruff", {
	on_attach = function(client)
		-- basedpyright provides hover
		client.server_capabilities.hoverProvider = false
	end,
})
