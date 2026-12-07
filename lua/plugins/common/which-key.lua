local mode = require("custom.mode")

local spec = {
    { "<leader>b", group = mode.is_debug() and "Buffer / Breakpoint" or "Buffer" },
    { "<leader>c", group = mode.is_debug() and "Build / Test / CMake / Code" or "Code / Format" },
    { "<leader>f", group = "Find (Telescope)" },
    { "<leader>g", group = "Git" },
    { "<leader>gd", group = "Diffview" },
    { "<leader>gh", group = "Git Hunk" },
    { "<leader>h", group = "Harpoon" },
    { "<leader>j", group = "Jump (Portal)" },
    { "<leader>m", group = "Mode" },
    { "<leader>r", group = "Run / Rename" },
    { "<leader>t", group = "Toggle / Terminal" },
    { "<leader>w", group = "Window / Workspace" },
    { "<leader>wt", group = "Split Terminal" },
    { "<leader>x", group = "Diagnostics (Trouble)" },
}

if mode.is_edit() then
    vim.list_extend(spec, {
        { "<leader>s", group = "Search/Replace" },
    })
end

if mode.is_debug() then
    vim.list_extend(spec, {
        { "<leader>d", group = "Debug (DAP) / Diagnostics" },
    })
end

if mode.is("cpp") then
    vim.list_extend(spec, {
        { "<leader>n", group = "Doxygen (Neogen)" },
    })
end

if mode.is("cpp_debug") then
    vim.list_extend(spec, {
        { "<leader>o", group = "Overseer" },
    })
end

return {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
        spec = spec,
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
