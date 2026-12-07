return {
    "nvim-treesitter/nvim-treesitter-context",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    event = { "BufReadPost", "BufNewFile" },
    opts = {
        enable = true,
        multiwindow = false,      -- 현재 활성 창에서만 표시
        max_lines = 5,            -- 상단에 고정할 최대 컨텍스트 줄 수
        min_window_height = 18,   -- 분할 창이 너무 작을 때는 본문 가독성을 위해 숨김
        line_numbers = true,
        multiline_threshold = 2,
        trim_scope = "outer",     -- max_lines 초과 시 가장 바깥쪽부터 생략
        mode = "cursor",          -- 기본은 커서 기준 (<leader>tC 로 topline 모드와 실시간 전환 가능)
        separator = nil,          -- 구분선 문자 대신 VSCode 스타일 하단 밑줄 하이라이트 사용
        zindex = 5,               -- 대시보드 플로팅 창(zindex 10)보다 아래에 그려지도록 낮춤
        on_attach = function(buf)
            if vim.api.nvim_buf_line_count(buf) > 25000 then
                return false
            end
            local name = vim.api.nvim_buf_get_name(buf)
            if name:match("%.pb%.h$") or name:match("%.pb%.cc$") or name:match("moc_.*%.cpp$") then
                return false
            end
            return true
        end,
    },
    config = function(_, opts)
        local tsc = require("treesitter-context")

        -- C 개발자용 추가 Tree-sitter Context 쿼리 확장
        local c_extra_rules = {
            {
                node = "preproc_elif",
                query = "(preproc_elif (_) (_) @context.end) @context",
            },
            {
                node = "preproc_elifdef",
                query = "(preproc_elifdef name: (identifier) (_) @context.end) @context",
            },
            {
                node = "preproc_if_in_field_declaration_list",
                query = "(preproc_if_in_field_declaration_list (_) (_) @context.end) @context",
            },
            {
                node = "preproc_ifdef_in_field_declaration_list",
                query = "(preproc_ifdef_in_field_declaration_list name: (identifier) (_) @context.end) @context",
            },
            {
                node = "preproc_elif_in_field_declaration_list",
                query = "(preproc_elif_in_field_declaration_list (_) (_) @context.end) @context",
            },
            {
                node = "preproc_else_in_field_declaration_list",
                query = "(preproc_else_in_field_declaration_list (_) (_) @context.end) @context",
            },
            {
                node = "preproc_if_in_enumerator_list",
                query = "(preproc_if_in_enumerator_list (_) (_) @context.end) @context",
            },
            {
                node = "preproc_ifdef_in_enumerator_list",
                query = "(preproc_ifdef_in_enumerator_list name: (identifier) (_) @context.end) @context",
            },
            {
                node = "preproc_elif_in_enumerator_list",
                query = "(preproc_elif_in_enumerator_list (_) (_) @context.end) @context",
            },
            {
                node = "preproc_else_in_enumerator_list",
                query = "(preproc_else_in_enumerator_list (_) (_) @context.end) @context",
            },
            {
                node = "initializer_pair",
                query = "(initializer_pair value: (initializer_list (_) @context.end)) @context",
            },
        }

        local configured = false

        local function extend_c_context_query()
            if configured then
                return
            end
            if not pcall(vim.treesitter.language.add, "c") then
                return
            end

            local ok_files, files = pcall(vim.treesitter.query.get_files, "c", "context")
            if not ok_files then
                return
            end

            local chunks = {}
            for _, filepath in ipairs(files) do
                local f = io.open(filepath, "r")
                if f then
                    local content = f:read("*a")
                    f:close()
                    if content and content ~= "" then
                        content = ("\n" .. content)
                            :gsub("\n%s*;+%s*inherits%s*:?[^\n]*", "")
                            :gsub("\n%s*;+%s*extends[^\n]*", "")
                            :sub(2)
                        table.insert(chunks, content)
                    end
                end
            end

            local base_query = table.concat(chunks, "\n")
            local additions = {}

            for _, rule in ipairs(c_extra_rules) do
                local escaped = rule.node:gsub("%-", "%%-")
                local already_defined = base_query:find("%(" .. escaped .. "[%s%)]") ~= nil
                if not already_defined and pcall(vim.treesitter.query.parse, "c", rule.query) then
                    table.insert(additions, rule.query)
                end
            end

            configured = true

            if #additions == 0 then
                return
            end

            local full_query = base_query .. "\n\n; C extra context rules\n" .. table.concat(additions, "\n")
            if pcall(vim.treesitter.query.parse, "c", full_query) then
                vim.treesitter.query.set("c", "context", full_query)
            end
        end

        extend_c_context_query()

        local augroup = vim.api.nvim_create_augroup("UserTreesitterContext", { clear = true })

        vim.api.nvim_create_autocmd("FileType", {
            group = augroup,
            pattern = { "c" },
            callback = extend_c_context_query,
        })

        tsc.setup(opts)

        local function set_hl()
            vim.api.nvim_set_hl(0, "TreesitterContext", { bg = "#1E1E1E" })
            vim.api.nvim_set_hl(0, "TreesitterContextLineNumber", { fg = "#858585", bg = "#1E1E1E" })
            vim.api.nvim_set_hl(0, "TreesitterContextBottom", { underline = true, sp = "#3C3C3C" })
            vim.api.nvim_set_hl(0, "TreesitterContextLineNumberBottom", {
                fg = "#858585",
                bg = "#1E1E1E",
                underline = true,
                sp = "#3C3C3C",
            })
        end
        set_hl()
        vim.api.nvim_create_autocmd("ColorScheme", {
            group = augroup,
            callback = set_hl,
        })

        vim.keymap.set("n", "[x", function()
            vim.cmd("normal! m'")
            tsc.go_to_context(vim.v.count1)
        end, { silent = true, desc = "상위 컨텍스트 시작으로 점프 (Treesitter Context)" })

        vim.keymap.set("n", "<leader>tc", "<cmd>TSContext toggle<cr>", {
            silent = true,
            desc = "Toggle Treesitter Context",
        })

        local current_mode = opts.mode or "cursor"
        vim.keymap.set("n", "<leader>tC", function()
            current_mode = (current_mode == "cursor") and "topline" or "cursor"
            opts.mode = current_mode
            tsc.setup(opts)
            vim.notify("Treesitter Context mode: " .. current_mode, vim.log.levels.INFO, { title = "TSContext" })
        end, { silent = true, desc = "Switch Context Mode cursor/topline (Treesitter Context)" })
    end,
}
