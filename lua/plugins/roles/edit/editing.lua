return {
    -- 1. 괄호·따옴표 감싸기/교체/삭제 (Surround)
    -- flash.nvim 의 's' 구문 선택 단축키와 대기시간(timeoutlen) 충돌이 없도록 'gs*' 접두사 사용
    {
        "echasnovski/mini.surround",
        version = false,
        event = "VeryLazy",
        opts = {
            mappings = {
                add = "gsa", -- 감싸기 추가 (예: gsaiw" , 비주얼 선택 후 gsa) )
                delete = "gsd", -- 감싸기 삭제 (예: gsd" , gsd) )
                find = "gsf", -- 오른쪽 닫는 괄호 찾기
                find_left = "gsF", -- 왼쪽 여는 괄호 찾기
                highlight = "gsh", -- 주변 괄호 강조 표시
                replace = "gsr", -- 감싸기 교체 (예: gsr"' , gsr)< )
                update_n_lines = "gsn", -- 탐색 줄 범위 업데이트
            },
        },
    },

    -- 2. 자동 괄호 닫기 및 중괄호 스마트 개행 (Autopairs)
    {
        "windwp/nvim-autopairs",
        event = "InsertEnter",
        opts = {
            check_ts = true, -- Treesitter 연동 (주석/문자열 내부에서 불필요한 자동 닫기 방지)
            ts_config = {
                lua = { "string" },
                javascript = { "template_string" },
            },
            fast_wrap = {
                map = "<M-e>", -- 입력 모드에서 Alt+e 로 뒤쪽 표현식을 빠르게 괄호로 감싸기
            },
        },
    },

    -- 3. 매크로 녹화·재생·편집 보조 (nvim-recorder)
    {
        "chrisgrieser/nvim-recorder",
        event = "VeryLazy",
        dependencies = {
            "rcarriga/nvim-notify",
        },
        opts = {
            slots = { "a", "b", "c" },
            dynamicSlots = "static",
            mapping = {
                startStopRecording = "q",
                playMacro = "Q",
                switchSlot = "<A-q>", -- <C-q> 대신 터미널/비주얼블록 충돌 없는 Alt+q 사용
                editMacro = "cq",
                deleteAllMacros = "dq",
                yankMacro = "yq",
                addBreakPoint = "##",
            },
            clear = false,
            lessNotifications = false,
            useNerdfontIcons = true,
        },
    },
}
