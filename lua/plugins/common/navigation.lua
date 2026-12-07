return {
    -- 1. 화면 내 임의 위치 2~3타 순간이동 및 Treesitter 구문 점프/선택
    {
        "folke/flash.nvim",
        event = "VeryLazy",
        ---@type Flash.Config
        opts = {
            modes = {
                search = {
                    enabled = true,
                },
            },
        },
        keys = {
            {
                "S",
                mode = { "n", "x", "o" },
                function()
                    require("flash").treesitter()
                end,
                desc = "Flash: Treesitter 구문 노드 선택",
            },
            {
                "r",
                mode = "o",
                function()
                    require("flash").remote()
                end,
                desc = "Flash: 원격(Remote) 조작 후 원래 커서 복귀",
            },
            {
                "R",
                mode = { "o", "x" },
                function()
                    require("flash").treesitter_search()
                end,
                desc = "Flash: 텍스트 검색 + Treesitter 범위 선택",
            },
            {
                "<c-s>",
                mode = { "c" },
                function()
                    require("flash").toggle()
                end,
                desc = "Flash: 일반 검색(/) 중 라벨 점프 토글",
            },
        },
    },

    -- 2. 자주 오가는 핵심 파일(.h / .c / .py 등) 핀 고정 및 즉시 전환 (Harpoon 2)
    -- (<leader>a 는 text_obj.lua 의 매개변수 스왑이므로 충돌 없는 <leader>h* 사용, 파일 선택은 <leader>e 사이드 패널 활용)
    {
        "ThePrimeagen/harpoon",
        branch = "harpoon2",
        dependencies = {
            "nvim-lua/plenary.nvim",
        },
        opts = {
            settings = {
                save_on_toggle = true,
                sync_on_ui_close = true,
                -- 자체 탭 워크스페이스(tcd) 경로별로 핀 목록이 독립 관리되도록 연동
                key = function()
                    return vim.fn.getcwd(0)
                end,
            },
        },
        config = function(_, opts)
            require("harpoon"):setup(opts)
        end,
        keys = {
            {
                "<leader>ha",
                function()
                    require("harpoon"):list():add()
                    vim.notify("현재 파일을 Harpoon에 고정했습니다.", vim.log.levels.INFO, { title = "Harpoon" })
                end,
                desc = "Harpoon: 현재 파일 추가",
            },
            {
                "<leader>hh",
                function()
                    local harpoon = require("harpoon")
                    harpoon.ui:toggle_quick_menu(harpoon:list(), {
                        border = "rounded",
                        title_pos = "center",
                    })
                end,
                desc = "Harpoon: 고정 파일 목록 토글",
            },
            {
                "<leader>hp",
                function()
                    require("harpoon"):list():prev()
                end,
                desc = "Harpoon: 이전 고정 파일",
            },
            {
                "<leader>hn",
                function()
                    require("harpoon"):list():next()
                end,
                desc = "Harpoon: 다음 고정 파일",
            },
        },
    },

    -- 3. 네이티브 Vim 마크(a-z / A-Z) 시각화 및 빠른 관리 (marks.nvim)
    {
        "chentoast/marks.nvim",
        event = "VeryLazy",
        opts = {
            default_mappings = true,
            signs = true,
            cyclic = true,
            refresh_interval = 250,
            sign_priority = { lower = 10, upper = 15, builtin = 8, bookmark = 20 },
            excluded_filetypes = {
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
                "pdfviewer_text",
                "workspace_list",
            },
            excluded_buftypes = {
                "nofile",
                "terminal",
                "prompt",
                "quickfix",
            },
        },
    },

    -- 4. Jumplist / Changelist 시각화 및 라벨 기반 즉시 점프 (portal.nvim)
    {
        "cbochs/portal.nvim",
        cmd = "Portal",
        opts = {
            window_options = {
                relative = "cursor",
                width = 80,
                height = 3,
                col = 2,
                focusable = false,
                border = "rounded",
                noautocmd = true,
            },
        },
        keys = {
            {
                "<leader>jo",
                "<cmd>Portal jumplist backward<cr>",
                desc = "Portal: Jumplist 이전 위치 미리보기 점프",
            },
            {
                "<leader>ji",
                "<cmd>Portal jumplist forward<cr>",
                desc = "Portal: Jumplist 다음 위치 미리보기 점프",
            },
            {
                "<leader>jO",
                "<cmd>Portal changelist backward<cr>",
                desc = "Portal: Changelist 이전 수정 위치 점프",
            },
            {
                "<leader>jI",
                "<cmd>Portal changelist forward<cr>",
                desc = "Portal: Changelist 다음 수정 위치 점프",
            },
        },
    },
}
