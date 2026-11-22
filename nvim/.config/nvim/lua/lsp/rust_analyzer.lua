vim.lsp.config("rust_analyzer", {
    settings = {
        ["rust-analyzer"] = {
            check = {
                command = "clippy",
            },

            imports = {
                granularity = {
                    group = "module",
                },
                prefix = "self",
            },

            inlayHints = {
                closureReturnTypeHints = {
                    enable = "always",
                },
                lifetimeElisionHints = {
                    enable = "skip_trivial",
                    useParameterNames = true,
                },
                discriminantHints = {
                    enable = "always",
                },
            },
        },
    },
})
