vim.lsp.config("ts_ls", {
	on_attach = function(client)
		-- tsserver's formatter is quirky; leave formatting to biome (only attaches in biome projects)
		client.server_capabilities.documentFormattingProvider = false
		client.server_capabilities.documentRangeFormattingProvider = false
	end,
})
