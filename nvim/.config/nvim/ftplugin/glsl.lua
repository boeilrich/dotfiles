-- glsl_analyzer reports no errors, so check shaders with glslang, the Khronos reference compiler
local stages = { "vert", "frag", "comp", "geom", "tesc", "tese" }
local severity = { ERROR = vim.diagnostic.severity.ERROR, WARNING = vim.diagnostic.severity.WARN }
local ns = vim.api.nvim_create_namespace("glslang")
local group = vim.api.nvim_create_augroup("Glslang", { clear = false })

-- from the extension (x.vert) or else the name (vertex.glsl, sky_frag.glsl); nil for anything else, e.g. includes
local function stage_of(path)
	if vim.list_contains(stages, vim.fn.fnamemodify(path, ":e")) then
		return vim.fn.fnamemodify(path, ":e")
	end
	for _, stage in ipairs(stages) do
		if ("." .. vim.fs.basename(path)):find("[._-]" .. stage) then
			return stage
		end
	end
end

-- OpenGL and Vulkan have different rules; #include only works in Vulkan mode
local function is_vulkan(text)
	for _, pattern in ipairs({ "[(,]%s*set%s*=", "push_constant", "gl_VertexIndex", "gl_InstanceIndex", "#include" }) do
		if text:find(pattern) then
			return true
		end
	end
end

local function check(buf)
	local path = vim.api.nvim_buf_get_name(buf)
	local stage = stage_of(path)
	if not stage or vim.fn.executable("glslang") == 0 then
		return
	end

	local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
	local cmd = { "glslang", "--stdin", "-S", stage }
	if is_vulkan(text) then
		vim.list_extend(cmd, { "-V", "-o", "/dev/null", "-I" .. vim.fs.dirname(path) })
	end

	local tick = vim.api.nvim_buf_get_changedtick(buf)
	vim.system(cmd, { stdin = text, text = true }, function(out)
		vim.schedule(function()
			-- closed or edited in the meantime: a newer check is on its way
			if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= tick then
				return
			end
			local diagnostics = {}
			-- errors go to stdout for OpenGL and to stderr for Vulkan
			for line in (out.stdout .. out.stderr):gmatch("[^\n]+") do
				local level, file, lnum, message = line:match("^(%u+): (.-):(%d+): (.*)")
				if severity[level] and not message:find("compilation terminated", 1, true) then
					local here = file == "0" or file == "stdin"
					diagnostics[#diagnostics + 1] = {
						lnum = here and math.max(tonumber(lnum) - 1, 0) or 0,
						col = 0,
						severity = severity[level],
						source = "glslang",
						-- an error in an included file goes on the first line, with its location
						message = vim.trim(
							(here and "" or file .. ":" .. lnum .. ": ") .. message:gsub("^'' :%s*", "")
						),
					}
				end
			end
			vim.diagnostic.set(ns, buf, diagnostics)
		end)
	end)
end

local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_clear_autocmds({ group = group, buffer = buf })
vim.api.nvim_create_autocmd({ "InsertLeave", "TextChanged" }, {
	group = group,
	buffer = buf,
	callback = function()
		check(buf)
	end,
})
-- loading still bumps changedtick after this file runs, which would discard the result
vim.schedule(function()
	if vim.api.nvim_buf_is_valid(buf) then
		check(buf)
	end
end)
