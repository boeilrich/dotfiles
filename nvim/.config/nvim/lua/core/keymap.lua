-- clear search highlight
vim.keymap.set("n", "<Esc>", "<CMD>nohlsearch<CR>", { desc = "Clear search highlight" })

-- Diagnostics
vim.keymap.set("n", "gl", vim.diagnostic.open_float, { desc = "Show diagnostic" })

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("LSPKeymap", { clear = true }),

	callback = function(args)
		local function opts(desc)
			return { buffer = args.buf, desc = desc }
		end

		-- Navigation
		vim.keymap.set("n", "gd", function()
			require("telescope.builtin").lsp_definitions()
		end, opts("Go to definition"))
		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, opts("Go to declaration"))
		vim.keymap.set("n", "gy", function()
			require("telescope.builtin").lsp_type_definitions()
		end, opts("Go to type definition"))
		vim.keymap.set("n", "gI", function()
			require("telescope.builtin").lsp_implementations()
		end, opts("Go to implementation"))
		vim.keymap.set("n", "gR", function()
			require("telescope.builtin").lsp_references()
		end, opts("References"))

		-- Code
		vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts("Code action"))
		vim.keymap.set("n", "<leader>cr", vim.lsp.buf.rename, opts("Rename symbol"))

		vim.keymap.set("n", "K", function()
			vim.lsp.buf.hover({
				max_width = 80,
				max_height = 20,
			})
		end, opts("Hover"))

		-- clangd only: the command is created by nvim-lspconfig on attach
		vim.keymap.set("n", "<leader>ch", function()
			if vim.fn.exists(":LspClangdSwitchSourceHeader") == 2 then
				vim.cmd("LspClangdSwitchSourceHeader")
			end
		end, opts("Switch source/header"))

		-- Symbols
		vim.keymap.set("n", "<leader>ss", function()
			require("telescope.builtin").lsp_document_symbols()
		end, opts("Document symbols"))
		vim.keymap.set("n", "<leader>sS", function()
			require("telescope.builtin").lsp_dynamic_workspace_symbols()
		end, opts("Workspace symbols"))

		-- Inlay hints
		vim.keymap.set("n", "<leader>th", function()
			local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = args.buf })
			vim.lsp.inlay_hint.enable(not enabled, { bufnr = args.buf })
		end, opts("Toggle inlay hints"))
	end,
})
