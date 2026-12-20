-- Headless first-run setup for the neovim config, run by install.sh after `:Lazy restore`.
--
-- The config installs treesitter parsers and mason packages lazily, on first use. That is fine
-- interactively but leaves a fresh machine half set up, so this script does it up front and waits
-- for every download and compile to finish.
--
-- Input (environment):
--   MASON_TOOLS  space-separated mason packages that are not language servers (stylua, shfmt, ...).
--                Language servers are not listed here: they come from `ensure_installed` in
--                lua/plugins/mason.lua, so the config stays the single source of truth.
--
-- Exits with status 1 and a list on stderr if anything could not be installed.

local lazy = require("lazy")
local Config = require("lazy.core.config")
local values = require("lazy.core.plugin").values

-- Generous: parsers compile from source and mason downloads whole toolchains.
local TIMEOUT_MS = 15 * 60 * 1000

--- Resolved `opts` table of a lazy.nvim plugin (the same one its `config` function receives).
---@param name string plugin name as lazy.nvim knows it
local function plugin_opts(name)
	return values(Config.plugins[name], "opts")
end

--- Install the treesitter parsers listed in plugins/treesitter.lua and wait for them.
---@return string[] failed description of every parser that is still missing
---@return integer count number of parsers that were requested
local function install_parsers()
	lazy.load({ plugins = { "nvim-treesitter" } })
	local wanted = plugin_opts("nvim-treesitter").ensure_installed
	require("nvim-treesitter").install(wanted):wait(TIMEOUT_MS)

	local installed = {}
	for _, lang in ipairs(require("nvim-treesitter.config").get_installed()) do
		installed[lang] = true
	end

	local failed = {}
	for _, lang in ipairs(wanted) do
		if not installed[lang] then
			failed[#failed + 1] = "treesitter parser " .. lang
		end
	end
	return failed, #wanted
end

--- Install the language servers from plugins/mason.lua plus $MASON_TOOLS and wait for them.
---@return string[] failed description of every package that is still missing
---@return integer count number of packages that were requested
local function install_mason_packages()
	lazy.load({ plugins = { "mason.nvim", "mason-lspconfig.nvim" } })
	local registry = require("mason-registry")

	-- Package metadata, including the lspconfig-name -> package-name mapping used below, only
	-- exists once the registry has been fetched; on a fresh machine that is not yet the case.
	local refreshed = false
	registry.refresh(function()
		refreshed = true
	end)
	vim.wait(60 * 1000, function()
		return refreshed
	end, 100)

	local names = vim.split(vim.env.MASON_TOOLS or "", " ", { trimempty = true })
	local to_package = require("mason-lspconfig").get_mappings().lspconfig_to_package
	for _, server in ipairs(plugin_opts("mason-lspconfig.nvim").ensure_installed) do
		names[#names + 1] = to_package[server] or server
	end

	local failed, packages = {}, {}
	for _, name in ipairs(names) do
		local ok, package = pcall(registry.get_package, name)
		if ok then
			packages[#packages + 1] = package
			if not package:is_installed() and not package:is_installing() then
				package:install()
			end
		else
			failed[#failed + 1] = "unknown mason package " .. name
		end
	end

	vim.wait(TIMEOUT_MS, function()
		for _, package in ipairs(packages) do
			if package:is_installing() then
				return false
			end
		end
		return true
	end, 500)

	for _, package in ipairs(packages) do
		if not package:is_installed() then
			failed[#failed + 1] = "mason package " .. package.name
		end
	end
	return failed, #packages
end

local parser_failures, parser_count = install_parsers()
local mason_failures, mason_count = install_mason_packages()

local failures = vim.list_extend(parser_failures, mason_failures)
if #failures > 0 then
	io.stderr:write("FAILED:\n  " .. table.concat(failures, "\n  ") .. "\n")
	vim.cmd("cquit 1")
end
io.stdout:write(("installed %d treesitter parsers, %d mason packages\n"):format(parser_count, mason_count))
