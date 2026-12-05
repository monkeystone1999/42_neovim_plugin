-- 42 C (Makefile) 비동기 빌드/Quickfix 연동 및 Python 현재 파일 빠른 실행 모듈
local M = {}

local python_env = require("custom.python_env")

local runner_state = {
    buf = nil,
    win = nil,
}

local function find_makefile_dir(bufnr)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local start_dir = (fname ~= "") and vim.fn.fnamemodify(fname, ":p:h") or vim.fn.getcwd(0)
    local found = vim.fs.find({ "Makefile", "makefile", "GNUmakefile" }, {
        path = start_dir,
        upward = true,
        type = "file",
    })
    if #found > 0 then
        return vim.fn.fnamemodify(found[1], ":h")
    end
    return nil
end

--- Makefile 비동기 빌드 후 에러 발생 시 Quickfix/Trouble 자동 표시
---@param target string?
function M.make_build(target)
    local bufnr = vim.api.nvim_get_current_buf()
    local make_dir = find_makefile_dir(bufnr)
    if not make_dir then
        vim.notify("상위 경로에서 Makefile을 찾을 수 없습니다.", vim.log.levels.WARN, { title = "Make" })
        return
    end

    -- 수정된 일반 버퍼가 있으면 빌드 전 자동 저장
    if vim.bo[bufnr].buftype == "" and vim.bo[bufnr].modified then
        vim.cmd("silent write")
    end

    local cmd = { "make" }
    local label = "make"
    if target and target ~= "" then
        for arg in target:gmatch("%S+") do
            table.insert(cmd, arg)
        end
        label = "make " .. target
    end

    vim.notify(string.format("%s 실행 중... (%s)", label, vim.fn.fnamemodify(make_dir, ":~")), vim.log.levels.INFO, {
        title = "Make",
    })

    vim.system(cmd, { cwd = make_dir, text = true }, function(res)
        vim.schedule(function()
            local output = ((res.stdout or "") .. "\n" .. (res.stderr or "")):gsub("\r\n", "\n")
            local lines = vim.split(output, "\n", { trimempty = true })

            vim.fn.setqflist({}, "r", {
                title = label .. " (" .. make_dir .. ")",
                lines = lines,
            })

            if res.code == 0 then
                vim.notify(label .. " 빌드 성공", vim.log.levels.INFO, { title = "Make" })
            else
                vim.notify(
                    string.format("%s 빌드 실패 (exit %d) — Quickfix에서 에러를 확인하세요.", label, res.code),
                    vim.log.levels.ERROR,
                    { title = "Make" }
                )
                local ok = pcall(vim.cmd, "Trouble qflist open focus=true")
                if not ok then
                    vim.cmd("copen")
                end
            end
        end)
    end)
end

local function close_runner_win()
    if runner_state.win and vim.api.nvim_win_is_valid(runner_state.win) then
        pcall(vim.api.nvim_win_close, runner_state.win, true)
    end
    runner_state.win = nil
end

--- 현재 Python 파일을 프로젝트 .venv(또는 python3)로 하단 분할 터미널에서 즉시 실행
function M.run_python_current_file()
    local bufnr = vim.api.nvim_get_current_buf()
    if vim.bo[bufnr].filetype ~= "python" then
        vim.notify("현재 버퍼는 Python 파일이 아닙니다.", vim.log.levels.WARN, { title = "Python Run" })
        return
    end

    local fname = vim.api.nvim_buf_get_name(bufnr)
    if fname == "" then
        vim.notify("먼저 파일을 저장해 주세요.", vim.log.levels.WARN, { title = "Python Run" })
        return
    end

    if vim.bo[bufnr].modified then
        vim.cmd("silent write")
    end

    local file_dir = vim.fn.fnamemodify(fname, ":p:h")
    local python_bin = python_env.resolve_python(file_dir)

    close_runner_win()
    if runner_state.buf and vim.api.nvim_buf_is_valid(runner_state.buf) then
        pcall(vim.api.nvim_buf_delete, runner_state.buf, { force = true })
    end

    vim.cmd("botright 14split")
    local win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(win, buf)

    vim.bo[buf].bufhidden = "wipe"
    vim.wo[win].number = false
    vim.wo[win].relativenumber = false
    vim.wo[win].signcolumn = "no"

    runner_state.win = win
    runner_state.buf = buf

    vim.fn.jobstart({ python_bin, fname }, {
        term = true,
        cwd = file_dir,
    })

    local opts = { buffer = buf, silent = true, nowait = true }
    vim.keymap.set("n", "q", close_runner_win, opts)
    vim.keymap.set("n", "<Esc>", close_runner_win, opts)
end

local function copy_template_to_cwd(template_rel, dest_name, title)
    local src = vim.fs.joinpath(vim.fn.stdpath("config"), template_rel)
    if vim.fn.filereadable(src) ~= 1 then
        vim.notify("템플릿 파일을 찾을 수 없습니다: " .. src, vim.log.levels.ERROR, { title = title })
        return
    end

    local dest = vim.fs.joinpath(vim.fn.getcwd(0), dest_name)
    if vim.fn.filereadable(dest) == 1 then
        vim.notify("이미 파일이 존재합니다: " .. dest, vim.log.levels.WARN, { title = title })
        return
    end

    local lines = vim.fn.readfile(src)
    vim.fn.writefile(lines, dest)
    vim.notify("생성 완료: " .. dest, vim.log.levels.INFO, { title = title })
end

function M.setup()
    -- Makefile 빌드 명령어 및 단축키
    vim.api.nvim_create_user_command("MakeBuild", function(opts)
        M.make_build(opts.args)
    end, { nargs = "?", desc = "Run Makefile build asynchronously and populate Quickfix" })

    vim.keymap.set("n", "<leader>cm", function()
        M.make_build()
    end, { silent = true, desc = "Make: 프로젝트 빌드 (Quickfix)" })

    vim.keymap.set("n", "<leader>cM", function()
        M.make_build("re")
    end, { silent = true, desc = "Make: 프로젝트 재빌드 (make re)" })

    -- Python 현재 파일 빠른 실행
    vim.api.nvim_create_user_command("PythonRun", function()
        M.run_python_current_file()
    end, { desc = "Run current Python file using detected .venv / python3" })

    vim.keymap.set("n", "<leader>rp", M.run_python_current_file, {
        silent = true,
        desc = "Python: 현재 파일 실행 (.venv 자동 감지)",
    })

    -- 42 프로젝트용 Ruff 설정 템플릿 생성 명령어
    vim.api.nvim_create_user_command("PythonInit42Ruff", function()
        copy_template_to_cwd("templates/ruff_42.toml", "ruff.toml", "42 Ruff")
    end, { desc = "현재 디렉터리에 42 기준 ruff.toml(79자, flake8/타입/docstring) 생성" })
end

return M
