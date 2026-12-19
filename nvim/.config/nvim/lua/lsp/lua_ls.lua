vim.lsp.config("lua_ls", {
	settings = {
		Lua = {
			runtime = {
				version = "LuaJIT",
				path = { "lua/?.lua", "lua/?/init.lua" },
			},

			-- knows the nvim runtime, so `vim` is defined and vim.* gets types/completion
			workspace = {
				checkThirdParty = false,
				library = { vim.env.VIMRUNTIME },
			},

			telemetry = {
				enable = false,
			},
		},
	},
})
