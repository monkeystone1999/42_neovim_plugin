-- 42 Norminette 비동기 진단 통합 모듈
-- C 파일(.c / .h) 열기 및 저장 시 norminette을 실행하여 Neovim vim.diagnostic 으로 표시합니다.
local M = {}

local ns = vim.api.nvim_create_namespace("norminette")
local enabled = true
local warned_missing = false
local seq = {}

--- norminette CLI 출력을 Neovim vim.Diagnostic 리스트로 파싱
---@param output string
---@return vim.Diagnostic[]
function M.parse(output)
    local diagnostics = {}
    if not output or output == "" then
        return diagnostics
    end

    for line in output:gmatch("[^\r\n]+") do
        local level, code, row, col, msg =
            line:match("^(%a+):%s+([%w_]+)%s+%(line:%s*(%d+),%s*col:%s*(%d+)%):%s*(.+)$")
        if (level == "Error" or level == "Notice") and code and row and col and msg then
            local severity = (level == "Error") and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN
            table.insert(diagnostics, {
                lnum = math.max(0, tonumber(row) - 1),
                col = math.max(0, tonumber(col) - 1),
                severity = severity,
                source = "norminette",
                code = code,
                message = string.format("[%s] %s", code, vim.trim(msg)),
            })
        end
    end

    return diagnostics
end

--- 현재 Norminette 활성화 여부 반환
---@return boolean
function M.is_enabled()
    return enabled
end

--- 특정 버퍼에 대해 Norminette 비동기 실행 및 진단 갱신
---@param bufnr integer?
function M.run(bufnr)
    bufnr = (not bufnr or bufnr == 0) and vim.api.nvim_get_current_buf() or bufnr
    if not vim.api.nvim_buf_is_valid(bufnr) then
        return
    end

    if not enabled then
        vim.diagnostic.reset(ns, bufnr)
        return
    end

    if vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].filetype ~= "c" then
        return
    end

    local fname = vim.api.nvim_buf_get_name(bufnr)
    if fname == "" or not (fname:match("%.c$") or fname:match("%.h$")) then
        return
    end
    if vim.fn.filereadable(fname) ~= 1 then
        return
    end

    if vim.fn.executable("norminette") ~= 1 then
        if not warned_missing then
            warned_missing = true
            vim.notify(
                "norminette 실행 파일을 PATH에서 찾을 수 없습니다.",
                vim.log.levels.WARN,
                { title = "Norminette" }
            )
        end
        vim.diagnostic.reset(ns, bufnr)
        return
    end

    local next_seq = (seq[bufnr] or 0) + 1
    seq[bufnr] = next_seq

    vim.system({ "norminette", fname }, { text = true }, function(res)
        vim.schedule(function()
            if seq[bufnr] ~= next_seq or not vim.api.nvim_buf_is_valid(bufnr) then
                return
            end
            if not enabled then
                vim.diagnostic.reset(ns, bufnr)
                return
            end

            local diagnostics = M.parse(res.stdout or "")
            vim.diagnostic.set(ns, bufnr, diagnostics, {})
        end)
    end)
end

--- Norminette 진단 토글
function M.toggle()
    enabled = not enabled
    if enabled then
        vim.notify("Norminette diagnostics: ON", vim.log.levels.INFO, { title = "Norminette" })
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
            if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "c" then
                M.run(buf)
            end
        end
    else
        vim.diagnostic.reset(ns)
        vim.notify("Norminette diagnostics: OFF", vim.log.levels.INFO, { title = "Norminette" })
    end
end

function M.setup()
    local group = vim.api.nvim_create_augroup("UserNorminette", { clear = true })

    -- 파일 열기(FileType=c) 및 저장 직후(c_formatter_42 포맷 저장 완료 후) 자동 진단 실행
    vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = { "c" },
        callback = function(ev)
            M.run(ev.buf)
        end,
    })

    vim.api.nvim_create_autocmd("BufWritePost", {
        group = group,
        pattern = { "*.c", "*.h" },
        callback = function(ev)
            M.run(ev.buf)
        end,
    })

    vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
        group = group,
        callback = function(ev)
            seq[ev.buf] = nil
        end,
    })

    vim.api.nvim_create_user_command("NorminetteRun", function()
        M.run(0)
    end, { desc = "Run Norminette on current C buffer" })

    vim.api.nvim_create_user_command("NorminetteToggle", function()
        M.toggle()
    end, { desc = "Toggle Norminette diagnostics" })

    vim.keymap.set("n", "<leader>tn", M.toggle, {
        silent = true,
        desc = "Toggle Norminette diagnostics",
    })
    vim.keymap.set("n", "<leader>cn", function()
        M.run(0)
    end, {
        silent = true,
        desc = "Norminette: 현재 파일 검사 실행",
    })
end

return M
