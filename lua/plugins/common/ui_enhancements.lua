return {
    -- 1. 들여쓰기 가이드라인 및 현재 스코프 강조
    {
        "lukas-reineke/indent-blankline.nvim",
        main = "ibl",
        event = { "BufReadPost", "BufNewFile" },
        opts = {
            indent = {
                char = "▏",
            },
            scope = {
                enabled = true,
                show_start = false,
                show_end = false,
            },
            exclude = {
                filetypes = {
                    "help",
                    "lazy",
                    "mason",
                    "notify",
                    "minifiles",
                    "harpoon",
                    "trouble",
                    "undotree",
                    "grug-far",
                    "DiffviewFiles",
                    "TelescopePrompt",
                    "qf",
                },
                buftypes = {
                    "terminal",
                    "nofile",
                    "quickfix",
                    "prompt",
                },
            },
        },
    },

    -- 2. 중첩 괄호 단계별 색상 구분
    {
        "HiPhish/rainbow-delimiters.nvim",
        event = { "BufReadPost", "BufNewFile" },
        main = "rainbow-delimiters.setup",
        opts = {},
    },

    -- 3. 커서 아래 동일 심볼 자동 하이라이트 (LSP / Treesitter 기반)
    {
        "RRethy/vim-illuminate",
        event = { "BufReadPost", "BufNewFile" },
        opts = {
            delay = 200,
            large_file_cutoff = 2000,
            large_file_overrides = {
                providers = { "lsp" },
            },
            filetypes_denylist = {
                "help",
                "lazy",
                "mason",
                "notify",
                "minifiles",
                "harpoon",
                "trouble",
                "undotree",
                "grug-far",
                "DiffviewFiles",
                "TelescopePrompt",
                "qf",
            },
        },
        config = function(_, opts)
            require("illuminate").configure(opts)
        end,
    },
}
