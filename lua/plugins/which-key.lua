return {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
        spec = {
            { "<leader>b", group = "Buffer (Winbuf)" },
            { "<leader>c", group = "Code / Format" },
            { "<leader>f", group = "Find (Telescope)" },
            { "<leader>g", group = "Git" },
            { "<leader>gd", group = "Diffview" },
            { "<leader>gh", group = "Git Hunk" },
            { "<leader>h", group = "Harpoon" },
            { "<leader>j", group = "Jump (Portal)" },
            { "<leader>r", group = "Run / Rename" },
            { "<leader>s", group = "Search/Replace" },
            { "<leader>t", group = "Toggle / Terminal" },
            { "<leader>w", group = "Window / Workspace" },
            { "<leader>wt", group = "Split Terminal" },
            { "<leader>x", group = "Diagnostics (Trouble)" },
        },
        -- desc가 없는(제외된) 단축키는 which-key에 표시하지 않음
        filter = function(mapping)
            return mapping.desc and mapping.desc ~= ""
        end,
        -- 기본 Vim 기능 프리셋은 text-object만 남기고 모두 비활성화
        plugins = {
            marks = false,
            registers = false,
            spelling = { enabled = false },
            presets = {
                operators = false,
                motions = false,
                text_objects = true,
                windows = false,
                nav = false,
                z = false,
                g = false,
            },
        },
    },
    keys = {
        {
            "<leader>?",
            function()
                require("which-key").show({ global = false })
            end,
            desc = "Buffer Local Keymaps (which-key)",
        },
    },
}
