return {
	{
		"catppuccin/nvim",
		name = "catppuccin",
		lazy = false,
		priority = 1000,
		config = function()
			require("catppuccin").setup({
				background = {
					dark = "mocha",
				},
				color_overrides = {
					mocha = {
						-- == MUTED COLORS == --

						rosewater = "#e8877f",
						flamingo = "#e8877f",
						red = "#e8877f",
						maroon = "#e8877f",
						pink = "#dc9bab",
						mauve = "#dc9bab",
						peach = "#e8a370",
						yellow = "#dbb679",
						green = "#b3c17e",
						teal = "#a3c39a",
						sky = "#a3c39a",
						sapphire = "#a3c39a",
						blue = "#94bdb2",
						lavender = "#94bdb2",
						text = "#e8dcc0",
						subtext1 = "#d6c9ab",
						subtext0 = "#c3b699",
						overlay2 = "#af9f87",
						overlay1 = "#9c8c76",
						overlay0 = "#63615c",
						surface2 = "#565450",
						surface1 = "#494744",
						surface0 = "#312f2c",
						base = "#141417",
						mantle = "#0e0e10",
						crust = "#09090b",
					},
				},
				transparent_background = false,
				show_end_of_buffer = true,
				-- explicit list: auto_integrations scans every plugin at startup (~2ms)
				auto_integrations = false,
				integrations = {
					gitsigns = true,
					blink_cmp = true,
					fidget = true,
					mini = true,
					mason = true,
					telescope = true,
				},
				styles = { types = { "bold" } },
				highlight_overrides = {
					all = function(colors)
						local hl = {
							-- UI
							CursorLineNr = { fg = colors.text },
							FloatBorder = { bg = colors.base, fg = colors.surface0 },
							GitSignsChange = { fg = colors.peach },
							LineNr = { fg = colors.overlay0 },
							NormalFloat = { bg = colors.base },
							Pmenu = { bg = colors.mantle, fg = "" },
							PmenuSel = { bg = colors.surface0, fg = "" },
							TelescopePromptCounter = { fg = colors.mauve, style = { "bold" } },
							TelescopePromptPrefix = { bg = colors.surface0 },
							TelescopeSelection = { bg = colors.surface0 },
							WinSeparator = { fg = colors.surface0 },
							YankHighlight = { bg = colors.surface2 },
							FidgetTitle = { fg = colors.peach },

							-- bold signs (merged into catppuccin's own fg)
							DiagnosticSignError = { style = { "bold" } },
							DiagnosticSignWarn = { style = { "bold" } },
							DiagnosticSignInfo = { style = { "bold" } },
							DiagnosticSignHint = { style = { "bold" } },
							DiagnosticSignOk = { style = { "bold" } },

							-- Treesitter captures (current nvim names; the pre-0.10 ones are no-ops)
							["@attribute"] = { fg = colors.mauve },
							["@boolean"] = { fg = colors.mauve },
							["@character"] = { fg = colors.teal },
							["@character.special"] = { fg = colors.yellow },
							["@constant"] = { fg = colors.text },
							["@constant.builtin"] = { fg = colors.mauve },
							["@constant.macro"] = { fg = colors.mauve },
							["@constructor"] = { fg = colors.green },
							["@function"] = { fg = colors.green },
							["@function.builtin"] = { fg = colors.green },
							["@function.call"] = { fg = colors.green },
							["@function.macro"] = { fg = colors.green },
							["@keyword"] = { fg = colors.red },
							["@keyword.conditional"] = { fg = colors.red, style = { "italic" } },
							["@keyword.directive"] = { fg = colors.mauve },
							["@keyword.directive.define"] = { fg = colors.mauve },
							["@keyword.exception"] = { fg = colors.red },
							["@keyword.function"] = { fg = colors.red },
							["@keyword.import"] = { fg = colors.red },
							["@keyword.modifier"] = { fg = colors.peach, style = { "bold" } },
							["@keyword.operator"] = { fg = colors.peach },
							["@keyword.repeat"] = { fg = colors.red },
							["@keyword.return"] = { fg = colors.red },
							["@label"] = { fg = colors.peach },
							["@markup.environment"] = { fg = colors.teal },
							["@markup.environment.name"] = { fg = colors.yellow, style = { "bold" } },
							["@markup.heading"] = { fg = colors.peach },
							["@markup.link.url"] = { fg = colors.blue },
							["@markup.list.checked"] = { fg = colors.green },
							["@markup.math"] = { fg = colors.blue },
							["@markup.raw"] = { link = "String" },
							["@module"] = { fg = colors.yellow },
							["@number"] = { fg = colors.mauve },
							["@number.float"] = { fg = colors.mauve },
							["@operator"] = { fg = colors.peach },
							["@property"] = { fg = colors.blue },
							["@punctuation.bracket"] = { fg = colors.text },
							["@punctuation.special"] = { fg = colors.blue },
							["@string"] = { fg = colors.teal },
							["@string.escape"] = { fg = colors.green },
							["@string.regexp"] = { fg = colors.green },
							["@string.special"] = { fg = colors.yellow },
							["@string.special.url"] = { fg = colors.blue },
							["@tag"] = { fg = colors.peach },
							["@tag.attribute"] = { fg = colors.green },
							["@tag.delimiter"] = { fg = colors.green },
							["@type.builtin"] = { fg = colors.yellow, style = { "bold" } },
							["@type.definition"] = { fg = colors.yellow, style = { "bold" } },
							["@variable"] = { fg = colors.text },
							["@variable.builtin"] = { fg = colors.mauve },
							["@variable.member"] = { fg = colors.blue },
							["@variable.parameter"] = { fg = colors.text },

							-- nvim links @lsp.type.* to the captures above; only override where the LSP knows better
							["@lsp.type.enumMember"] = { fg = colors.blue },
						}

						-- vim syntax groups; the captures above inherit from these, so they set most of the palette
						for color, groups in pairs({
							red = { "Conditional", "Repeat", "Keyword", "Typedef", "Exception", "Statement" },
							peach = { "StorageClass", "Tag", "Label", "Structure", "Operator", "Title" },
							mauve = { "Boolean", "Number", "Float" },
							yellow = { "Special", "SpecialChar" },
							teal = { "Macro" },
						}) do
							for _, group in ipairs(groups) do
								hl[group] = { fg = colors[color] }
							end
						end
						hl.Function = { fg = colors.green, style = { "bold" } }

						-- borderless telescope: border and title share the pane's background
						for pane, bg in pairs({
							Prompt = colors.surface0,
							Results = colors.mantle,
							Preview = colors.crust,
						}) do
							hl["Telescope" .. pane .. "Normal"] = { bg = bg }
							hl["Telescope" .. pane .. "Border"] = { bg = bg, fg = bg }
							hl["Telescope" .. pane .. "Title"] = { bg = bg, fg = bg }
						end

						return hl
					end,
				},
			})

			vim.cmd.colorscheme("catppuccin")
		end,
	},
}
