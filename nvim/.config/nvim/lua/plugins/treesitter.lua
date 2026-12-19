return {
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
		event = "BufReadPost",
		build = ":TSUpdate",
		-- also read by install.sh to install the parsers up front
		opts = {
			ensure_installed = {
				"rust",
				"c",
				"cpp",
				"lua",
				"python",
				"javascript",
				"typescript",
				"tsx",
				"sql",
				"json",
				"xml",
				"yaml",
				"toml",
				"glsl",
				"hlsl",
				"markdown",
				"markdown_inline",
				"bash",
				"zsh",
				"vim",
				"vimdoc",
				"cmake",
				"make",
			},
		},
		config = function(_, opts)
			require("nvim-treesitter").install(opts.ensure_installed)
		end,
	},
	{
		"nvim-treesitter/nvim-treesitter-textobjects",
		branch = "main",
		event = "BufReadPost",
		dependencies = { "nvim-treesitter/nvim-treesitter" },
		opts = { select = { lookahead = true } },
		config = function(_, opts)
			require("nvim-treesitter-textobjects").setup(opts)

			local select = require("nvim-treesitter-textobjects.select").select_textobject
			for lhs, query in pairs({
				af = "@function.outer",
				["if"] = "@function.inner",
				ac = "@class.outer",
				ic = "@class.inner",
				aa = "@parameter.outer",
				ia = "@parameter.inner",
			}) do
				vim.keymap.set({ "x", "o" }, lhs, function()
					select(query, "textobjects")
				end, { desc = "Select " .. query })
			end
		end,
	},
}
