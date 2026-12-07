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
        last_program_by_cwd[cwd] = chosen
        return chosen
    end
    return require("dap").ABORT
end

local function prompt_args()
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local prev = last_args_by_cwd[cwd] or ""
    local input = vim.fn.input("Program arguments: ", prev)
    last_args_by_cwd[cwd] = input
    if not input or vim.trim(input) == "" then
        return {}
    end
    return vim.split(vim.trim(input), "%s+")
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
                    handlers = {}, -- 설치된 디버거를 nvim-dap에 자동 등록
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

            -- 3. 좌측 SignColumn 중단점 및 현재 실행 줄 아이콘 설정
            vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointRejected", { text = "○", texthl = "DiagnosticInfo", linehl = "", numhl = "" })
            vim.fn.sign_define("DapBreakpointLog", { text = "◈", texthl = "DiagnosticHint", linehl = "", numhl = "" })
            vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual", numhl = "" })

            -- 4. 디버깅 시작/종료 시 DAP UI 자동 열기 및 닫기 연동
            dap.listeners.before.attach.dapui_config = function()
                dapui.open()
            end
            dap.listeners.before.launch.dapui_config = function()
                dapui.open()
            end
            dap.listeners.before.event_terminated.dapui_config = function()
                dapui.close()
            end
            dap.listeners.before.event_exited.dapui_config = function()
                dapui.close()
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
