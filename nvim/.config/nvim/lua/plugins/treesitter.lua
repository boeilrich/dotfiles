return {
    {
        "nvim-treesitter/nvim-treesitter",
        branch = "main",
        event = "BufReadPost",
        build = ":TSUpdate",
        config = function()
            require("nvim-treesitter").install({
                "rust",
                "c",
                "cpp",
                "lua",
                "python",
                "javascript",
                "typescript",
                "sql",
                "json",
                "xml",
                "yaml",
                "toml",
                "glsl",
                "markdown",
                "markdown_inline",
                "bash",
                "vim",
                "vimdoc",
                "cmake",
                "make",
            })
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
                vim.keymap.set({ "x", "o" }, lhs, function() select(query, "textobjects") end)
            end
        end,
    },
}
