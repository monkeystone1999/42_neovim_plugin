-- stevearc/conform.nvim : 포매터 통합 및 저장 시 자동 포맷
-- C: c_formatter_42 (42 Norm)
-- Python: ruff (import 정리 + 포맷팅 + 필요 시 lint 자동 수정)
-- Lua: stylua
local warned_missing_cf42 = false

return {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
        {
            "<leader>cf",
            function()
                local ft = vim.bo.filetype
                if ft == "c" then
                    if vim.fn.executable("c_formatter_42") ~= 1 then
                        vim.notify(
                            "c_formatter_42 실행 파일을 PATH에서 찾을 수 없습니다.",
                            vim.log.levels.WARN,
                            { title = "Conform" }
                        )
                        return
                    end
                    require("conform").format({ async = true, lsp_format = "never" })
                else
                    require("conform").format({ async = true, lsp_format = "fallback" })
                end
            end,
            mode = { "n", "x" },
            desc = "Format buffer / selection (Conform)",
        },
        {
            "<leader>cF",
            function()
                if vim.bo.filetype ~= "python" then
                    vim.notify("Ruff 자동 수정은 Python 버퍼에서만 지원됩니다.", vim.log.levels.INFO, { title = "Ruff" })
                    return
                end
                require("conform").format({
                    async = true,
                    formatters = { "ruff_fix", "ruff_organize_imports", "ruff_format" },
                    lsp_format = "never",
                })
            end,
            mode = "n",
            desc = "Python: Ruff Fix + Organize Imports + Format",
        },
        {
            "<leader>tf",
            function()
                vim.g.disable_autoformat = not vim.g.disable_autoformat
                vim.notify(
                    "Format on save: " .. (vim.g.disable_autoformat and "OFF" or "ON"),
                    vim.log.levels.INFO,
                    { title = "Conform" }
                )
            end,
            desc = "Toggle format on save (Conform)",
        },
    },
    ---@module "conform"
    ---@type conform.setupOpts
    opts = {
        formatters = {
            -- c_formatter_42 의 @helper.locally_scoped 정규식(\)\n\{...\n\}\n)은
            -- 마지막 함수의 '}' 뒤에 개행(\n)이 없으면 매칭에 실패해 align_local 이 건너뛰어지고,
            -- 그 결과 clang-format 이 넣은 공백(size_t i;, int j;)이 탭으로 복구되지 않는 버그가 있음.
            -- 항상 끝에 '\n'을 붙여 전달하고, 출력 끝의 불필요한 빈 줄(EMPTY_LINE_EOF)은 제거한다.
            c_formatter_42 = {
                meta = {
                    description = "42 Norm C formatter (trailing newline safe wrapper)",
                },
                condition = function()
                    return vim.fn.executable("c_formatter_42") == 1
                end,
                format = function(_, ctx, lines, callback)
                    local cwd = (ctx.dirname and vim.fn.isdirectory(ctx.dirname) == 1) and ctx.dirname
                        or vim.fn.getcwd()
                    local input = table.concat(lines, "\n") .. "\n"

                    local ok, err_or_proc = pcall(
                        vim.system,
                        { "c_formatter_42" },
                        {
                            cwd = cwd,
                            stdin = input,
                            text = true,
                        },
                        vim.schedule_wrap(function(res)
                            if res.code ~= 0 then
                                local msg = (res.stderr and res.stderr ~= "") and res.stderr
                                    or (res.stdout and res.stdout ~= "") and res.stdout
                                    or ("c_formatter_42 exited with code " .. tostring(res.code))
                                callback(msg)
                                return
                            end

                            local out_lines = vim.split(res.stdout or "", "\r?\n")
                            if ctx.range then
                                if #out_lines > 0 and out_lines[#out_lines] == "" then
                                    table.remove(out_lines)
                                end
                            else
                                while #out_lines > 1 and out_lines[#out_lines] == "" do
                                    table.remove(out_lines)
                                end
                                if ctx.buf and vim.api.nvim_buf_is_valid(ctx.buf) then
                                    vim.bo[ctx.buf].eol = true
                                    vim.bo[ctx.buf].fixeol = true
                                end
                            end

                            if #out_lines == 0 then
                                out_lines = { "" }
                            end

                            callback(nil, out_lines)
                        end)
                    )
                    if not ok then
                        callback("c_formatter_42 execution failed: " .. tostring(err_or_proc))
                    end
                end,
            },
            -- 프로젝트에 별도 ruff.toml / pyproject.toml이 없을 때 42 flake8 기준(79자) 적용
            ruff_format = {
                prepend_args = function(_, ctx)
                    local python_env = require("custom.python_env")
                    if python_env.has_ruff_config(ctx.dirname) then
                        return {}
                    end
                    return { "--line-length", "79" }
                end,
            },
        },
        formatters_by_ft = {
            c = { "c_formatter_42" },
            python = { "ruff_organize_imports", "ruff_format" },
            lua = { "stylua" },
            ["_"] = { "trim_whitespace" },
        },
        default_format_opts = {
            lsp_format = "fallback",
        },
        -- 저장 시 자동 포맷 (<leader>tf 로 전역 토글, vim.b.disable_autoformat = true 로 버퍼별 끄기)
        format_on_save = function(bufnr)
            if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
                return
            end

            local ft = vim.bo[bufnr].filetype
            if ft == "c" then
                if vim.fn.executable("c_formatter_42") ~= 1 then
                    if not warned_missing_cf42 then
                        warned_missing_cf42 = true
                        vim.notify(
                            "c_formatter_42가 설치되어 있지 않아 C 자동 포맷을 건너뜁니다.",
                            vim.log.levels.WARN,
                            { title = "Conform" }
                        )
                    end
                    return
                end
                return { timeout_ms = 1500, lsp_format = "never" }
            end

            return { timeout_ms = 1000, lsp_format = "fallback" }
        end,
        notify_on_error = true,
    },
    init = function()
        -- gq 연산자가 conform을 사용하도록 설정
        vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"

        -- :FormatDisable[!] / :FormatEnable  (! = 현재 버퍼만)
        vim.api.nvim_create_user_command("FormatDisable", function(args)
            if args.bang then
                vim.b.disable_autoformat = true
            else
                vim.g.disable_autoformat = true
            end
        end, { bang = true, desc = "Disable format on save (! = buffer only)" })

        vim.api.nvim_create_user_command("FormatEnable", function()
            vim.b.disable_autoformat = false
            vim.g.disable_autoformat = false
        end, { desc = "Enable format on save" })
    end,
}
