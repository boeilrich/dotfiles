return {
	{
		"nvim-telescope/telescope.nvim",
		tag = "v0.2.2",
		lazy = true,
		dependencies = {
			{ "nvim-mini/mini.icons" },
			{ "nvim-lua/plenary.nvim" },
			{
				"nvim-telescope/telescope-fzf-native.nvim",
				build = "cmake -S. -Bbuild -DCMAKE_BUILD_TYPE=Release && cmake --build build --config Release --target install",
			},
		},
		opts = {
			defaults = {
				borderchars = { "─", "│", "─", "│", "┌", "┐", "┘", "└" },
				file_ignore_patterns = {
					"%.git/",
				},
			},
			extensions = {
				fzf = {
					fuzzy = true,
					override_generic_sorter = true,
					override_file_sorter = true,
					case_mode = "smart_case",
				},
			},
			pickers = {
				find_files = {
					hidden = true,
				},
			},
		},
		keys = {
			{ "<leader>ff", "<CMD>Telescope find_files<CR>", desc = "Find Files" },
			{ "<leader>fg", "<CMD>Telescope live_grep<CR>", desc = "Live Grep" },
			{ "<leader>fb", "<CMD>Telescope buffers<CR>", desc = "Buffers" },
			{ "<leader>fs", "<CMD>Telescope treesitter<CR>", desc = "Treesitter Symbols" },
			{ "<leader>fd", "<CMD>Telescope find_files cwd=~/.dotfiles<CR>", desc = "Find dotfiles" },
			{ "<leader>fm", "<CMD>Telescope man_pages<CR>", desc = "Man pages" },
			{ "<leader>fx", "<CMD>Telescope diagnostics<CR>", desc = "Diagnostics" },
			{ "<leader>fr", "<CMD>Telescope resume<CR>", desc = "Resume last picker" },
		},
		config = function(_, opts)
			require("telescope").setup(opts)
			require("telescope").load_extension("fzf")

			vim.api.nvim_create_autocmd("User", {
				group = vim.api.nvim_create_augroup("TelescopePreview", { clear = true }),
				pattern = "TelescopePreviewerLoaded",
				callback = function()
					vim.wo.number = true
				end,
			})
		end,
	},
}
