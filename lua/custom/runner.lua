-- 42_debug 전용 빌드 / 실행 / 테스트 / Valgrind / 릴리즈(제출) 검증 모듈
local M = {}

local python_env = require("custom.python_env")

local runner_state = {
    buf = nil,
    win = nil,
}

local last_binary_by_cwd = {}
local last_args_by_cwd = {}
local last_test_by_cwd = {}

local function find_makefile_path(bufnr)
    local fname = (bufnr and vim.api.nvim_buf_is_valid(bufnr)) and vim.api.nvim_buf_get_name(bufnr) or ""
    local start_dir = (fname ~= "") and vim.fn.fnamemodify(fname, ":p:h") or vim.fn.getcwd(0)
    local found = vim.fs.find({ "Makefile", "makefile", "GNUmakefile" }, {
        path = start_dir,
        upward = true,
        type = "file",
    })
    return found[1]
end

local function find_makefile_dir(bufnr)
    local mf = find_makefile_path(bufnr)
    if mf then
        return vim.fn.fnamemodify(mf, ":h")
    end
    return nil
end

local function makefile_has_target(mf_path, target)
    if not mf_path or vim.fn.filereadable(mf_path) ~= 1 then
        return false
    end
    local lines = vim.fn.readfile(mf_path)
    local pat = "^" .. vim.pesc(target) .. "%s*:"
    for _, line in ipairs(lines) do
        if line:match(pat) then
            return true
        end
    end
    return false
end

local function close_runner_win()
    if runner_state.win and vim.api.nvim_win_is_valid(runner_state.win) then
        pcall(vim.api.nvim_win_close, runner_state.win, true)
    end
    runner_state.win = nil
end

--- 하단 분할 터미널 창에서 명령 실행 (표준 입력/출력 지원, 노멀 모드 q/<Esc> 닫기)
---@param cmd string|string[]
---@param opts? { cwd?: string, enter_insert?: boolean, height?: integer }
local function open_runner_terminal(cmd, opts)
    opts = opts or {}
    local cwd = opts.cwd or vim.fs.normalize(vim.fn.getcwd(0))
    local height = opts.height or 14

    close_runner_win()
    if runner_state.buf and vim.api.nvim_buf_is_valid(runner_state.buf) then
        pcall(vim.api.nvim_buf_delete, runner_state.buf, { force = true })
    end

    vim.cmd(string.format("botright %dsplit", height))
    local win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(win, buf)

    vim.bo[buf].bufhidden = "wipe"
    vim.wo[win].number = false
    vim.wo[win].relativenumber = false
    vim.wo[win].signcolumn = "no"

    runner_state.win = win
    runner_state.buf = buf

    vim.fn.jobstart(cmd, {
        term = true,
        cwd = cwd,
    })

    local map_opts = { buffer = buf, silent = true, nowait = true }
    vim.keymap.set("n", "q", close_runner_win, map_opts)
    vim.keymap.set("n", "<Esc>", close_runner_win, map_opts)

    if opts.enter_insert then
        vim.cmd("startinsert")
    end
end

local function is_executable_binary(path)
    local uv = vim.uv or vim.loop
    local st = uv.fs_stat(path)
    if not st or st.type ~= "file" then
        return false
    end
    if bit.band(st.mode, 73) == 0 then
        return false
    end
    local f = io.open(path, "rb")
    if not f then
        return false
    end
    local magic = f:read(4)
    f:close()
    return magic == "\127ELF"
        or magic == "\207\250\237\254"
        or magic == "\206\250\237\254"
        or magic == "\254\237\250\207"
        or magic == "\254\237\250\206"
end

local function detect_executable(cwd)
    if last_binary_by_cwd[cwd] and vim.fn.filereadable(last_binary_by_cwd[cwd]) == 1 then
        return last_binary_by_cwd[cwd]
    end
    local uv = vim.uv or vim.loop
    local handle = uv.fs_scandir(cwd)
    if not handle then
        return cwd .. "/"
    end
    local best, best_mtime = nil, -1
    while true do
        local name, typ = uv.fs_scandir_next(handle)
        if not name then
            break
        end
        if typ == "file" and not vim.startswith(name, ".") then
            local full = cwd .. "/" .. name
            if is_executable_binary(full) then
                local st = uv.fs_stat(full)
                local mtime = (st and st.mtime and st.mtime.sec) or 0
                if mtime > best_mtime then
                    best_mtime = mtime
                    best = full
                end
            end
        end
    end
    return best or (cwd .. "/")
end

local function resolve_binary_and_args(args_str)
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local default_bin = detect_executable(cwd)
    local bin = vim.fn.input("Executable: ", default_bin, "file")
    if not bin or vim.trim(bin) == "" then
        return nil
    end
    bin = vim.fn.fnamemodify(vim.trim(bin), ":p")
    last_binary_by_cwd[cwd] = bin

    local args
    if args_str and vim.trim(args_str) ~= "" then
        args = vim.trim(args_str)
    else
        args = vim.fn.input("Arguments (optional): ", last_args_by_cwd[cwd] or "")
    end
    last_args_by_cwd[cwd] = args or ""

    local argv = { bin }
    if args and vim.trim(args) ~= "" then
        for token in vim.trim(args):gmatch("%S+") do
            table.insert(argv, token)
        end
    end
    return argv, cwd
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

    vim.system(cmd, { cwd = make_dir, env = { PWD = make_dir }, text = true }, function(res)
        vim.schedule(function()
            local output = ((res.stdout or "") .. "\n" .. (res.stderr or "")):gsub("\r\n", "\n")
            local lines = vim.split(output, "\n", { trimempty = true })

            vim.fn.setqflist({}, "r", {
                title = label .. " (" .. make_dir .. ")",
                lines = lines,
            })

            if res.code == 0 then
                vim.notify(label .. " 성공", vim.log.levels.INFO, { title = "Make" })
            else
                vim.notify(
                    string.format("%s 실패 (exit %d) — Quickfix에서 에러를 확인하세요.", label, res.code),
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

--- 컴파일된 C 바이너리를 하단 터미널에서 실행 (표준 입력 지원)
---@param args_str string?
function M.run_binary(args_str)
    local argv, cwd = resolve_binary_and_args(args_str)
    if not argv then
        return
    end
    open_runner_terminal(argv, { cwd = cwd, enter_insert = true })
end

--- 컴파일된 C 바이너리를 Valgrind 메모리 누수 검사 모드로 실행
---@param args_str string?
function M.run_valgrind(args_str)
    if vim.fn.executable("valgrind") ~= 1 then
        vim.notify("valgrind 실행 파일을 PATH에서 찾을 수 없습니다.", vim.log.levels.WARN, { title = "Valgrind" })
        return
    end
    local argv, cwd = resolve_binary_and_args(args_str)
    if not argv then
        return
    end
    local cmd = {
        "valgrind",
        "--leak-check=full",
        "--show-leak-kinds=all",
        "--track-origins=yes",
        "--track-fds=yes",
    }
    vim.list_extend(cmd, argv)
    open_runner_terminal(cmd, { cwd = cwd, enter_insert = true, height = 18 })
end

--- 테스트 실행 (Makefile test 타겟 / pytest / 커스텀 테스트 명령어 기억)
---@param custom_cmd string?
function M.run_test(custom_cmd)
    local bufnr = vim.api.nvim_get_current_buf()
    local cwd = find_makefile_dir(bufnr) or vim.fs.normalize(vim.fn.getcwd(0))
    local cmd_str = custom_cmd and vim.trim(custom_cmd) or ""

    if cmd_str == "" then
        local default_cmd = last_test_by_cwd[cwd]
        if not default_cmd then
            local mf = find_makefile_path(bufnr)
            if makefile_has_target(mf, "test") then
                default_cmd = "make test"
            elseif vim.bo[bufnr].filetype == "python" then
                default_cmd = python_env.resolve_python(cwd) .. " -m pytest"
            else
                default_cmd = "make test"
            end
        end
        cmd_str = vim.fn.input("Test command: ", default_cmd)
        cmd_str = vim.trim(cmd_str or "")
    end

    if cmd_str == "" then
        return
    end

    last_test_by_cwd[cwd] = cmd_str
    open_runner_terminal({ vim.o.shell, "-c", cmd_str }, { cwd = cwd, enter_insert = false, height = 16 })
end

--- 42 제출/릴리즈 전 일괄 점검 (Norminette -> make fclean && make -> git status)
function M.release_check()
    local bufnr = vim.api.nvim_get_current_buf()
    local root = find_makefile_dir(bufnr) or vim.fs.normalize(vim.fn.getcwd(0))
    local mf = find_makefile_path(bufnr)

    local steps = {
        "echo '=========================================='",
        "echo ' [42 Release Check] " .. root:gsub("'", "'\\''") .. "'",
        "echo '=========================================='",
    }

    if vim.fn.executable("norminette") == 1 then
        table.insert(steps, "echo '\n>>> 1. Norminette Check'")
        table.insert(steps, "norminette")
    else
        table.insert(steps, "echo '\n>>> 1. Norminette Check (skipped: norminette not found)'")
    end

    if mf then
        table.insert(steps, "echo '\n>>> 2. Clean Rebuild (make fclean && make)'")
        if makefile_has_target(mf, "fclean") then
            table.insert(steps, "make fclean && make")
        else
            table.insert(steps, "make re || make")
        end
    else
        table.insert(steps, "echo '\n>>> 2. Build Check (skipped: no Makefile)'")
    end

    table.insert(steps, "echo '\n>>> 3. Git Status'")
    table.insert(steps, "git status --short 2>/dev/null || echo '(not a git repository)'")
    table.insert(steps, "echo '\n=========================================='")
    table.insert(steps, "echo ' [Done] Press q or <Esc> to close'")
    table.insert(steps, "echo '=========================================='")

    local script = table.concat(steps, "; ")
    open_runner_terminal({ vim.o.shell, "-c", script }, { cwd = root, enter_insert = false, height = 18 })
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
    open_runner_terminal({ python_bin, fname }, { cwd = file_dir, enter_insert = true })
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

--- 42 편집/디버그 공통 프로젝트 템플릿 명령어 등록
function M.setup_templates()
    vim.api.nvim_create_user_command("PythonInit42Ruff", function()
        copy_template_to_cwd("templates/ruff_42.toml", "ruff.toml", "42 Ruff")
    end, { desc = "현재 디렉터리에 42 기준 ruff.toml(79자, flake8/타입/docstring) 생성" })
end

--- 42_debug 전용 빌드 / 실행 / 테스트 / Valgrind / 릴리즈 검증 명령어 및 단축키 등록
function M.setup()
    M.setup_templates()

    -- Makefile 빌드 / 클린 명령어 및 단축키
    vim.api.nvim_create_user_command("MakeBuild", function(opts)
        M.make_build(opts.args)
    end, { nargs = "?", desc = "Run Makefile build asynchronously and populate Quickfix" })

    vim.keymap.set("n", "<leader>cm", function()
        M.make_build()
    end, { silent = true, desc = "Make: 프로젝트 빌드 (Quickfix)" })

    vim.keymap.set("n", "<leader>cM", function()
        M.make_build("re")
    end, { silent = true, desc = "Make: 프로젝트 재빌드 (make re)" })

    vim.keymap.set("n", "<leader>cc", function()
        M.make_build("clean")
    end, { silent = true, desc = "Make: 오브젝트 정리 (make clean)" })

    vim.keymap.set("n", "<leader>cC", function()
        M.make_build("fclean")
    end, { silent = true, desc = "Make: 전체 정리 (make fclean)" })

    -- 바이너리 실행 / Valgrind / 테스트 / 릴리즈 점검
    vim.api.nvim_create_user_command("MakeRun", function(opts)
        M.run_binary(opts.args)
    end, { nargs = "*", desc = "Run compiled C executable in bottom terminal" })

    vim.keymap.set("n", "<leader>cr", function()
        M.run_binary()
    end, { silent = true, desc = "42 Run: 컴파일된 바이너리 실행" })

    vim.api.nvim_create_user_command("MakeValgrind", function(opts)
        M.run_valgrind(opts.args)
    end, { nargs = "*", desc = "Run compiled C executable under Valgrind leak check" })

    vim.keymap.set("n", "<leader>cv", function()
        M.run_valgrind()
    end, { silent = true, desc = "42 Valgrind: 메모리 누수 검사 실행" })

    vim.api.nvim_create_user_command("MakeTest", function(opts)
        M.run_test(opts.args)
    end, { nargs = "*", desc = "Run project test command (make test / pytest / custom)" })

    vim.keymap.set("n", "<leader>ct", function()
        M.run_test()
    end, { silent = true, desc = "42 Test: 테스트 명령 실행" })

    vim.api.nvim_create_user_command("ReleaseCheck42", function()
        M.release_check()
    end, { desc = "42 Release Check: Norminette + fclean/make + git status" })

    vim.keymap.set("n", "<leader>cR", M.release_check, {
        silent = true,
        desc = "42 Release: 제출 전 일괄 점검 (Norm + Rebuild + Git)",
    })

    -- Python 현재 파일 빠른 실행
    vim.api.nvim_create_user_command("PythonRun", function()
        M.run_python_current_file()
    end, { desc = "Run current Python file using detected .venv / python3" })

    vim.keymap.set("n", "<leader>rp", M.run_python_current_file, {
        silent = true,
        desc = "Python: 현재 파일 실행 (.venv 자동 감지)",
    })
end

return M
