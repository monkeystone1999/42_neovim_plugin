-- Debug/Build/Test/Release 공통 DAP 설정 (42_debug / cpp_debug 공유)
local last_program_by_cwd = {}
local last_args_by_cwd = {}

local function is_elf_or_macho_exec(path)
    local stat = (vim.uv or vim.loop).fs_stat(path)
    if not stat or stat.type ~= "file" then
        return false
    end
    -- 실행 권한 비트(0111) 확인
    if bit.band(stat.mode, 73) == 0 then
        return false
    end
    local f = io.open(path, "rb")
    if not f then
        return false
    end
    local magic = f:read(4)
    f:close()
    if not magic then
        return false
    end
    -- ELF(\x7fELF) 또는 Mach-O 매직 넘버
    return magic == "\127ELF"
        or magic == "\207\250\237\254"
        or magic == "\206\250\237\254"
        or magic == "\254\237\250\207"
        or magic == "\254\237\250\206"
end

--- 현재 작업 디렉터리(depth 1~2)에서 실행 가능한 C/C++ 바이너리 후보 탐색
local function detect_default_executable(cwd)
    if last_program_by_cwd[cwd] and vim.fn.filereadable(last_program_by_cwd[cwd]) == 1 then
        return last_program_by_cwd[cwd]
    end

    local uv = vim.uv or vim.loop
    local candidates = {}
    local skip = { [".git"] = true, ["node_modules"] = true, [".cache"] = true, [".venv"] = true }

    local function scan(dir, depth)
        if depth > 2 then
            return
        end
        local handle = uv.fs_scandir(dir)
        if not handle then
            return
        end
        while true do
            local name, typ = uv.fs_scandir_next(handle)
            if not name then
                break
            end
            if not skip[name] and not vim.startswith(name, ".") then
                local full = dir .. "/" .. name
                if typ == "file" and is_elf_or_macho_exec(full) then
                    local st = uv.fs_stat(full)
                    table.insert(candidates, {
                        path = full,
                        mtime = (st and st.mtime and st.mtime.sec) or 0,
                    })
                elseif typ == "directory" and depth == 1 then
                    scan(full, depth + 1)
                end
            end
        end
    end

    scan(cwd, 1)
    table.sort(candidates, function(a, b)
        return a.mtime > b.mtime
    end)

    if #candidates > 0 then
        return candidates[1].path
    end
    return cwd .. "/"
end

local function prompt_executable()
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local default_path = detect_default_executable(cwd)
    local chosen = vim.fn.input("Executable path: ", default_path, "file")
    if chosen and chosen ~= "" then
        chosen = vim.fn.fnamemodify(chosen, ":p")
        if vim.fn.isdirectory(chosen) == 1 then
            vim.notify("디렉터리가 아닌 실행 파일 경로를 지정해 주세요: " .. chosen, vim.log.levels.WARN, { title = "DAP" })
            return require("dap").ABORT
        end
        last_program_by_cwd[cwd] = chosen
        return chosen
    end
    return require("dap").ABORT
end

--- 심볼릭 링크 / 외장 디스크 마운트 환경에서 바이너리 DWARF 경로(DW_AT_comp_dir)와
--- 현재 Neovim 버퍼 경로가 어긋나 중단점이 거부(○)되는 현상을 방지하기 위한 sourceMap 자동 생성
local function build_source_map(program_path)
    local uv = vim.uv or vim.loop
    local source_map = {}

    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local real_cwd = uv.fs_realpath(cwd)
    real_cwd = real_cwd and vim.fs.normalize(real_cwd) or cwd

    local open_files = {}
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted and vim.bo[buf].buftype == "" then
            local name = vim.api.nvim_buf_get_name(buf)
            if name ~= "" then
                open_files[#open_files + 1] = vim.fs.normalize(name)
            end
        end
    end

    local function has_open_file_under(dir)
        local prefix = dir .. "/"
        for _, f in ipairs(open_files) do
            if vim.startswith(f, prefix) then
                return true
            end
        end
        return false
    end

    local editor_uses_symlink = (cwd ~= real_cwd) and (has_open_file_under(cwd) or not has_open_file_under(real_cwd))

    local function add_mapping(from_dir, to_dir)
        if not from_dir or not to_dir or from_dir == "" or to_dir == "" then
            return
        end
        from_dir = vim.fs.normalize(from_dir)
        to_dir = vim.fs.normalize(to_dir)
        if from_dir == to_dir or has_open_file_under(from_dir) then
            return
        end
        source_map[from_dir] = to_dir
    end

    -- 1) ELF 바이너리의 DWARF CU 헤더(depth 1)에서 실제 컴파일 디렉터리(DW_AT_comp_dir) 추출 및 매핑
    if type(program_path) == "string" and program_path ~= "" and vim.fn.executable("readelf") == 1 then
        local f = io.open(program_path, "rb")
        local magic = f and f:read(4) or nil
        if f then
            f:close()
        end
        if magic == "\127ELF" then
            local out = vim.fn.system({
                "readelf",
                "--wide",
                "--debug-dump=info",
                "--dwarf-depth=1",
                program_path,
            })
            if vim.v.shell_error == 0 and type(out) == "string" and out ~= "" then
                local has_cu = false
                local cur_name = nil
                local cur_comp_dir = nil

                local function flush_cu()
                    if not cur_comp_dir then
                        return
                    end
                    local comp_dir = vim.fs.normalize(cur_comp_dir)
                    if not has_open_file_under(comp_dir) then
                        local mapped = nil
                        local real_comp = uv.fs_realpath(comp_dir)
                        real_comp = real_comp and vim.fs.normalize(real_comp) or nil

                        -- (a) 열린 버퍼 경로 중 상대 소스 경로(DW_AT_name)로 끝나는 버퍼에서 로컬 루트 역산
                        if cur_name and not vim.startswith(cur_name, "/") then
                            local suffix = "/" .. vim.fs.normalize(cur_name)
                            for _, bf in ipairs(open_files) do
                                if bf:sub(-#suffix) == suffix then
                                    mapped = bf:sub(1, #bf - #suffix)
                                    break
                                end
                            end
                        end

                        -- (b) realpath 기반 에디터 경로(물리 경로 또는 심볼릭 링크 경로) 매칭
                        if not mapped and real_comp then
                            if editor_uses_symlink then
                                if real_comp == real_cwd then
                                    mapped = cwd
                                elseif vim.startswith(real_comp, real_cwd .. "/") then
                                    mapped = cwd .. real_comp:sub(#real_cwd + 1)
                                end
                            elseif real_comp ~= comp_dir then
                                mapped = real_comp
                            end
                        end

                        -- (c) 마운트 구조 등으로 realpath 가 달라도 cwd 아래 동일 상대 경로 파일이 존재하면 매칭
                        if not mapped and cur_name and not vim.startswith(cur_name, "/") then
                            local candidate = vim.fs.normalize(cwd .. "/" .. cur_name)
                            if vim.fn.filereadable(candidate) == 1 then
                                mapped = cwd
                            end
                        end

                        if mapped then
                            add_mapping(comp_dir, mapped)
                        end
                    end
                    cur_name = nil
                    cur_comp_dir = nil
                end

                for line in out:gmatch("[^\r\n]+") do
                    if line:find("DW_TAG_compile_unit", 1, true) then
                        flush_cu()
                        has_cu = true
                    elseif line:find("DW_AT_name", 1, true) then
                        local val = line:match("DW_AT_name%s*:.*:%s*(.-)%s*$")
                            or line:match("DW_AT_name%s*:%s*(.-)%s*$")
                        if val and val ~= "" then
                            cur_name = val
                        end
                    elseif line:find("DW_AT_comp_dir", 1, true) then
                        local val = line:match("DW_AT_comp_dir%s*:.*:%s*(/.-)%s*$")
                            or line:match("DW_AT_comp_dir%s*:%s*(/.-)%s*$")
                        if val and val ~= "" then
                            cur_comp_dir = val
                        end
                    end
                end
                flush_cu()

                if not has_cu then
                    vim.schedule(function()
                        vim.notify(
                            "실행 파일에 디버그 심볼(-g)이 없어 중단점이 동작하지 않습니다.\nMakefile의 CFLAGS에 -g3 추가 후 <Space>cM (make re)으로 재빌드하세요.",
                            vim.log.levels.WARN,
                            { title = "DAP (codelldb)" }
                        )
                    end)
                end
            end
        end
    end

    -- 2) cwd / 환경변수 PWD 와 realpath 간 기본 폴백 (Attach 모드 및 비-ELF 대비)
    if cwd ~= real_cwd then
        if editor_uses_symlink then
            add_mapping(real_cwd, cwd)
        else
            add_mapping(cwd, real_cwd)
        end
    end

    local env_pwd = vim.env.PWD and vim.env.PWD ~= "" and vim.fs.normalize(vim.env.PWD) or nil
    if env_pwd and env_pwd ~= cwd then
        local real_env_pwd = uv.fs_realpath(env_pwd)
        real_env_pwd = real_env_pwd and vim.fs.normalize(real_env_pwd) or nil
        if real_env_pwd == real_cwd and not editor_uses_symlink then
            add_mapping(env_pwd, cwd)
        end
    end

    return next(source_map) ~= nil and source_map or nil
end

--- 따옴표("3 2 1" 또는 '3 2 1')로 묶인 단일 인자와 공백 구분 인자를 모두 지원하도록 파싱
local function parse_cli_args(raw)
    local args = {}
    local cur = {}
    local quote = nil
    local has_token = false
    local i = 1
    local len = #raw

    while i <= len do
        local ch = raw:sub(i, i)
        if quote then
            if ch == "\\" and i < len and raw:sub(i + 1, i + 1) == quote then
                cur[#cur + 1] = quote
                i = i + 2
            elseif ch == quote then
                quote = nil
                i = i + 1
            else
                cur[#cur + 1] = ch
                i = i + 1
            end
        else
            if ch == '"' or ch == "'" then
                quote = ch
                has_token = true
                i = i + 1
            elseif ch:match("%s") then
                if has_token then
                    args[#args + 1] = table.concat(cur)
                    cur = {}
                    has_token = false
                end
                i = i + 1
            else
                cur[#cur + 1] = ch
                has_token = true
                i = i + 1
            end
        end
    end

    if has_token then
        args[#args + 1] = table.concat(cur)
    end
    return args
end

local function prompt_args()
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local prev = last_args_by_cwd[cwd] or ""
    local input = vim.fn.input("Program arguments: ", prev)
    last_args_by_cwd[cwd] = input
    if not input or vim.trim(input) == "" then
        return {}
    end
    return parse_cli_args(vim.trim(input))
end

local function attach_codelldb_enrich_config(adapter)
    if type(adapter) ~= "table" or adapter._symlink_enriched then
        return adapter
    end
    local prev_enrich = adapter.enrich_config
    adapter.enrich_config = function(final_config, on_config)
        local enriched = vim.deepcopy(final_config)
        if type(enriched.program) == "string" and enriched.program ~= "" then
            local auto_map = build_source_map(enriched.program)
            if auto_map then
                enriched.sourceMap = vim.tbl_extend("keep", enriched.sourceMap or {}, auto_map)
                -- 심볼릭 링크/마운트 경로 불일치 환경에서도 파일명 기반으로 중단점이 확실히 바인딩되도록 보강
                if enriched.breakpointMode == nil then
                    enriched.breakpointMode = "file"
                end
            end
        end
        if type(prev_enrich) == "function" then
            prev_enrich(enriched, on_config)
        else
            on_config(enriched)
        end
    end
    adapter._symlink_enriched = true
    return adapter
end

return {
    {
        "mfussenegger/nvim-dap",
        dependencies = {
            -- 1. DAP UI 및 비동기 I/O 의존성
            "rcarriga/nvim-dap-ui",
            "nvim-neotest/nvim-nio",

            -- 2. 디버깅 중 코드 줄 옆에 변수 값 실시간 표시
            {
                "theHamsta/nvim-dap-virtual-text",
                opts = {
                    commented = true, -- 주석 형태로 깔끔하게 변수 값 표시
                },
            },

            -- 3. Mason을 통한 디버거(codelldb) 자동 설치 및 어댑터 자동 연결
            {
                "jay-babu/mason-nvim-dap.nvim",
                dependencies = { "mason-org/mason.nvim" },
                opts = {
                    ensure_installed = {
                        "codelldb", -- C / C++ 전용 LLDB 디버거 어댑터
                    },
                    automatic_installation = true,
                    handlers = {
                        function(config)
                            require("mason-nvim-dap").default_setup(config)
                        end,
                        codelldb = function(config)
                            if type(config.adapters) == "table" then
                                attach_codelldb_enrich_config(config.adapters)
                            elseif type(config.adapters) == "function" then
                                local orig_fn = config.adapters
                                config.adapters = function(cb, client_cfg)
                                    orig_fn(function(resolved_adapter)
                                        cb(attach_codelldb_enrich_config(resolved_adapter))
                                    end, client_cfg)
                                end
                            end
                            local dap_mod = require("dap")
                            local saved_c = dap_mod.configurations.c
                            local saved_cpp = dap_mod.configurations.cpp
                            require("mason-nvim-dap").default_setup(config)
                            if saved_c then
                                dap_mod.configurations.c = saved_c
                            end
                            if saved_cpp then
                                dap_mod.configurations.cpp = saved_cpp
                            end
                        end,
                    },
                },
            },
        },
        keys = {
            -- 중단점(Breakpoint) 관리 (winbuf 의 <leader>bd/<leader>bD 와 접두사 충돌 방지)
            {
                "<leader>bp",
                function()
                    require("dap").toggle_breakpoint()
                end,
                desc = "DAP: 중단점(Breakpoint) 토글",
            },
            {
                "<leader>bP",
                function()
                    require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
                end,
                desc = "DAP: 조건부 중단점 설정",
            },
            {
                "<leader>bl",
                function()
                    require("dap").set_breakpoint(nil, nil, vim.fn.input("Log point message: "))
                end,
                desc = "DAP: 로그포인트(Logpoint) 설정",
            },

            -- 실행 제어 (F5~F12 및 <leader>d* 단축키 모두 지원)
            {
                "<F5>",
                function()
                    require("dap").continue()
                end,
                desc = "DAP: 디버깅 시작 / 계속 (Continue)",
            },
            {
                "<leader>dc",
                function()
                    require("dap").continue()
                end,
                desc = "DAP: 디버깅 시작 / 계속 (Continue)",
            },
            {
                "<F10>",
                function()
                    require("dap").step_over()
                end,
                desc = "DAP: 다음 줄로 이동 (Step Over)",
            },
            {
                "<leader>do",
                function()
                    require("dap").step_over()
                end,
                desc = "DAP: 다음 줄로 이동 (Step Over)",
            },
            {
                "<F11>",
                function()
                    require("dap").step_into()
                end,
                desc = "DAP: 함수 내부로 진입 (Step Into)",
            },
            {
                "<leader>di",
                function()
                    require("dap").step_into()
                end,
                desc = "DAP: 함수 내부로 진입 (Step Into)",
            },
            {
                "<F12>",
                function()
                    require("dap").step_out()
                end,
                desc = "DAP: 함수 밖으로 나오기 (Step Out)",
            },
            {
                "<leader>dO",
                function()
                    require("dap").step_out()
                end,
                desc = "DAP: 함수 밖으로 나오기 (Step Out)",
            },
            {
                "<leader>dr",
                function()
                    require("dap").run_last()
                end,
                desc = "DAP: 직전 디버그 세션 다시 실행",
            },

            -- UI 제어 및 표현식 평가 / 세션 종료
            {
                "<leader>du",
                function()
                    require("dapui").toggle()
                end,
                desc = "DAP: 디버거 UI 창 토글",
            },
            {
                "<leader>de",
                function()
                    require("dapui").eval()
                end,
                mode = { "n", "v" },
                desc = "DAP: 커서/선택 영역 변수 값 평가 (Eval)",
            },
            {
                "<leader>dt",
                function()
                    require("dap").terminate()
                end,
                desc = "DAP: 디버깅 종료 (Terminate)",
            },
        },
        config = function()
            local dap = require("dap")
            local dapui = require("dapui")

            -- 1. DAP UI 기본 레이아웃 초기화
            dapui.setup()

            -- 2. C / C++ 바이너리 직접 실행·인자 전달·프로세스 연결 기본 구성 (42_debug 및 비-CMake 프로젝트용)
            local c_cpp_configs = {
                {
                    name = "Launch executable (codelldb)",
                    type = "codelldb",
                    request = "launch",
                    program = prompt_executable,
                    cwd = "${workspaceFolder}",
                    stopOnEntry = false,
                },
                {
                    name = "Launch executable with arguments (codelldb)",
                    type = "codelldb",
                    request = "launch",
                    program = prompt_executable,
                    args = prompt_args,
                    cwd = "${workspaceFolder}",
                    stopOnEntry = false,
                },
                {
                    name = "Attach to process (codelldb)",
                    type = "codelldb",
                    request = "attach",
                    pid = require("dap.utils").pick_process,
                    cwd = "${workspaceFolder}",
                },
            }

            dap.configurations.c = c_cpp_configs
            dap.configurations.cpp = c_cpp_configs

            -- 이미 등록된 codelldb 어댑터가 있다면 enrich_config 보정 보장
            if type(dap.adapters.codelldb) == "table" then
                attach_codelldb_enrich_config(dap.adapters.codelldb)
            end

            -- 3. 좌측 SignColumn 중단점 및 현재 실행 줄 아이콘 설정
            vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointRejected", { text = "○", texthl = "DiagnosticInfo", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointLog", { text = "◈", texthl = "DiagnosticHint", linehl = "", numhl = "" })
            vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual", numhl = "" })

            -- 4. 디버깅 시작/종료 시 DAP UI 자동 열기·닫기 및 상태 알림 연동
            local stopped_once = false

            dap.listeners.before.attach.dapui_config = function()
                stopped_once = false
                dapui.open()
            end
            dap.listeners.before.launch.dapui_config = function()
                stopped_once = false
                dapui.open()
            end
            dap.listeners.after.event_stopped.dapui_config = function()
                stopped_once = true
            end
            dap.listeners.before.event_terminated.dapui_config = function()
                if stopped_once then
                    dapui.close()
                end
            end
            dap.listeners.before.event_exited.dapui_config = function(_, body)
                local code = body and body.exitCode or 0
                if stopped_once then
                    dapui.close()
                else
                    vim.schedule(function()
                        vim.notify(
                            string.format(
                                "중단점에 멈추지 않고 프로그램이 바로 종료되었습니다 (exit code: %s).\n하단 dap-repl 창의 출력을 확인하세요 (닫기: q / <Space>du).",
                                tostring(code)
                            ),
                            vim.log.levels.WARN,
                            { title = "DAP (codelldb)" }
                        )
                    end)
                end
            end

            -- 5. DAP UI 분할 창에서 q 또는 <Esc> 입력 시 전체 DAP UI 레이아웃을 한 번에 닫기
            vim.api.nvim_create_autocmd("FileType", {
                group = vim.api.nvim_create_augroup("DapUiCloseKeymaps", { clear = true }),
                pattern = {
                    "dapui_scopes",
                    "dapui_breakpoints",
                    "dapui_stacks",
                    "dapui_watches",
                    "dapui_console",
                    "dap-repl",
                },
                callback = function(ev)
                    local opts = { buffer = ev.buf, silent = true, nowait = true, desc = "Close DAP UI" }
                    vim.keymap.set("n", "q", function()
                        dapui.close()
                    end, opts)
                    vim.keymap.set("n", "<Esc>", function()
                        dapui.close()
                    end, opts)
                end,
            })
        end,
    },
}
