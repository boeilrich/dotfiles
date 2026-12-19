-- autocommand for highlighting yank
vim.api.nvim_create_autocmd("TextYankPost", {
	group = vim.api.nvim_create_augroup("Yank", { clear = true }),
	callback = function()
		vim.hl.on_yank({ higroup = "YankHighlight", timeout = 75 })
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("Treesitter", { clear = true }),
	callback = function()
		if pcall(vim.treesitter.start) then
			vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
		end
	end,
})

-- mini.statusline only redraws on cursor/mode events; refresh the macro indicator
vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
	group = vim.api.nvim_create_augroup("MacroIndicator", { clear = true }),
	callback = function()
		vim.schedule(vim.cmd.redrawstatus)
	end,
})
