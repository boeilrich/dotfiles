return {
    {
        "lewis6991/gitsigns.nvim",
        event = "VeryLazy",
        keys = {
            { "<leader>hb", function() require("gitsigns").blame_line({ full = true }) end, desc = "Blame line" },
        },
        opts = {
            current_line_blame = true,
            current_line_blame_opts = {
                virt_text_pos = "right_align",
                delay = 500,
            },
            attach_to_untracked = false,
            update_debounce = 200,
            max_file_length = 25000,
        },
    },
}
