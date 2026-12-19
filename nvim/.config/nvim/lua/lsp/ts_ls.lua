vim.lsp.config("ts_ls", {
	on_attach = function(client)
		-- tsserver's formatter is quirky; conform formats with prettier or biome
		client.server_capabilities.documentFormattingProvider = false
		client.server_capabilities.documentRangeFormattingProvider = false
	end,
})
