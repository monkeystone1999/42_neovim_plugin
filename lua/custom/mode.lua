-- 내부 커스텀 모드 관리 모듈 (42 / 42_debug / cpp / cpp_debug)
-- - 2x2 구조: Family(42 | cpp) x Role(edit | debug)
-- - :Mode <tab> 으로 사용 가능한 모드 자동완성
-- - :Mode (인자 없음) 실행 시 대화형 선택 UI 표시
-- - :ModeToggle (<leader>md) 로 같은 영역의 edit <-> debug 즉시 전환
-- - 비활성 role/mode 플러그인 스펙에 cond = false 자동 주입 (:Lazy clean 보호)
-- - Neovim 0.12 내장 :restart + 임시 세션으로 작업 상태를 유지한 채 즉시 모드 전환
local M = {}

---@class ModeDef
---@field name string    사용자 명령어 및 상태 저장에 쓰이는 모드 이름
---@field family string  도메인 영역 ("42" | "cpp")
---@field role string    역할 레이어 ("edit" | "debug")
---@field dir string     lua/plugins/modes/<dir> 폴더명 (Lua 모듈 식별자)
---@field label string   상태바(lualine) 표시용 짧은 라벨
---@field color string   상태바 뱃지 강조 색상
---@field desc string    모드 설명

---@type ModeDef[]
M.MODES = {
    {
        name = "42",
        family = "42",
        role = "edit",
        dir = "ft42",
        label = "42",
        color = "#ff9e64",
        desc = "42 Editing (C / Python / Norminette / 42 Header / Edit Tools)",
    },
    {
        name = "42_debug",
        family = "42",
        role = "debug",
        dir = "ft42_debug",
        label = "42:DBG",
        color = "#f7768e",
        desc = "42 Debug / Build / Test / Release (Makefile / DAP / Valgrind / Norminette)",
    },
    {
        name = "cpp",
        family = "cpp",
        role = "edit",
        dir = "cpp",
        label = "CPP",
        color = "#7aa2f7",
        desc = "C/C++ Editing & Docs (clangd / Doxygen / Obsidian / Edit Tools)",
    },
    {
        name = "cpp_debug",
        family = "cpp",
        role = "debug",
        dir = "cpp_debug",
        label = "CPP:DBG",
        color = "#2ac3de",
        desc = "C/C++ Debug / Build / Test / Release (CMake / CTest / DAP / Overseer)",
    },
}

local ROLES = { "edit", "debug" }

-- 이전 버전("pro") 상태 파일/환경변수 호환 매핑
local LEGACY_ALIASES = {
    pro = "cpp",
}

local DEFAULT_MODE = "42"
local current_mode = nil

local mode_by_name = {}
local mode_by_family_role = {}
for _, def in ipairs(M.MODES) do
    mode_by_name[def.name] = def
    mode_by_family_role[def.family] = mode_by_family_role[def.family] or {}
    mode_by_family_role[def.family][def.role] = def.name
end

local function normalize_mode_name(name)
    if type(name) ~= "string" then
        return nil
    end
    local trimmed = vim.trim(name)
    trimmed = LEGACY_ALIASES[trimmed] or trimmed
    if mode_by_name[trimmed] then
        return trimmed
    end
    return nil
end

local function state_file_path()
    return vim.fs.joinpath(vim.fn.stdpath("state"), "nvim_mode")
end

local function session_file_path()
    return vim.fs.joinpath(vim.fn.stdpath("state"), "mode_switch_session.vim")
end

local function ensure_state_dir()
    local dir = vim.fn.stdpath("state")
    if vim.fn.isdirectory(dir) == 0 then
        pcall(vim.fn.mkdir, dir, "p")
    end
end

local function read_persisted_mode()
    local path = state_file_path()
    local f = io.open(path, "r")
    if not f then
        return nil
    end
    local content = f:read("*l")
    f:close()
    if not content then
        return nil
    end
    return normalize_mode_name(content)
end

local function write_persisted_mode(mode_name)
    ensure_state_dir()
    local f, err = io.open(state_file_path(), "w")
    if not f then
        return false, err
    end
    f:write(mode_name .. "\n")
    f:close()
    return true
end

--- 등록된 모드 이름 목록 반환 (자동완성/UI 순서 유지)
---@return string[]
function M.list()
    local names = {}
    for _, def in ipairs(M.MODES) do
        names[#names + 1] = def.name
    end
    return names
end

--- 유효한 모드 이름인지 확인
---@param name string?
---@return boolean
function M.is_valid(name)
    return normalize_mode_name(name) ~= nil
end

--- 모드 메타데이터 반환
---@param name string?
---@return ModeDef
function M.meta(name)
    local resolved = name and normalize_mode_name(name) or M.get()
    return mode_by_name[resolved] or mode_by_name[DEFAULT_MODE]
end

--- 시작 시 현재 모드 초기화 (NVIM_MODE 환경변수 -> state 파일 -> 기본값 "42")
---@return string
function M.init()
    if current_mode then
        return current_mode
    end

    local env_mode = normalize_mode_name(vim.env.NVIM_MODE)
    if env_mode then
        current_mode = env_mode
    else
        current_mode = read_persisted_mode() or DEFAULT_MODE
    end

    vim.g.nvim_mode = current_mode
    return current_mode
end

--- 현재 활성 모드 이름 반환
---@return string
function M.get()
    if not current_mode then
        return M.init()
    end
    return current_mode
end

--- 현재 모드가 지정된 이름과 정확히 일치하는지 확인
---@param name string
---@return boolean
function M.is(name)
    return M.get() == (LEGACY_ALIASES[name] or name)
end

--- 현재(또는 지정) 모드의 영역("42" | "cpp") 반환
---@param name string?
---@return string
function M.family(name)
    return M.meta(name).family
end

--- 현재 모드의 영역이 지정된 family와 일치하는지 확인
---@param family string
---@return boolean
function M.is_family(family)
    return M.family() == family
end

--- 현재 모드가 42 영역(42 / 42_debug)인지 확인
---@return boolean
function M.is_42()
    return M.family() == "42"
end

--- 현재 모드가 cpp 영역(cpp / cpp_debug)인지 확인
---@return boolean
function M.is_cpp()
    return M.family() == "cpp"
end

--- 현재(또는 지정) 모드의 역할("edit" | "debug") 반환
---@param name string?
---@return string
function M.role(name)
    return M.meta(name).role
end

--- 현재 모드가 Editing 영역(42 / cpp)인지 확인
---@return boolean
function M.is_edit()
    return M.role() == "edit"
end

--- 현재 모드가 Debug/Build/Test/Release 영역(42_debug / cpp_debug)인지 확인
---@return boolean
function M.is_debug()
    return M.role() == "debug"
end

--- 플러그인 스펙 테이블에 cond = false 를 재귀적으로 주입
--- (enabled 는 건드리지 않으므로 :Lazy clean 시 디스크에서 삭제되지 않음)
---@param spec any
---@param out table[]
local function collect_disabled_specs(spec, out)
    if type(spec) ~= "table" then
        return
    end

    -- 단일 플러그인 스펙: { "owner/repo", ... } 또는 { dir = "...", ... } 또는 { url = "...", ... }
    if type(spec[1]) == "string" or spec.dir ~= nil or spec.url ~= nil or spec.name ~= nil then
        local copy = vim.deepcopy(spec)
        copy.cond = false
        out[#out + 1] = copy
        return
    end

    -- 스펙 리스트: { { "a/b", ... }, { "c/d", ... } }
    for _, item in ipairs(spec) do
        collect_disabled_specs(item, out)
    end
end

--- 지정한 lua/plugins/<rel_dir> 디렉터리에 .lua 스펙 파일이 존재하는지 확인
---@param rel_dir string 예: "roles/edit", "modes/cpp_debug"
---@return string[]
local function find_plugin_files(rel_dir)
    local files = vim.api.nvim_get_runtime_file("lua/plugins/" .. rel_dir .. "/*.lua", true)
    table.sort(files)
    return files
end

--- 비활성 레이어 디렉터리(lua/plugins/<rel_dir>/*.lua)의 모든 스펙을 cond = false 로 로드
---@param rel_dir string 예: "roles/debug", "modes/ft42"
---@return table[]
local function load_disabled_specs(rel_dir)
    local disabled = {}
    local seen_mods = {}
    local files = find_plugin_files(rel_dir)

    for _, filepath in ipairs(files) do
        local normalized = filepath:gsub("\\", "/")
        local mod_path = normalized:match("/lua/(plugins/" .. vim.pesc(rel_dir) .. "/[^/]+)%.lua$")
            or normalized:match("^lua/(plugins/" .. vim.pesc(rel_dir) .. "/[^/]+)%.lua$")
        if mod_path then
            local mod_name = mod_path:gsub("/", ".")
            if not seen_mods[mod_name] then
                seen_mods[mod_name] = true
                local ok, mod_spec = pcall(require, mod_name)
                if ok and type(mod_spec) == "table" then
                    collect_disabled_specs(mod_spec, disabled)
                elseif not ok then
                    vim.schedule(function()
                        vim.notify(
                            string.format("비활성 모드 스펙 로드 실패 (%s): %s", mod_name, tostring(mod_spec)),
                            vim.log.levels.WARN,
                            { title = "Mode" }
                        )
                    end)
                end
            end
        end
    end

    return disabled
end

--- 레이어 디렉터리를 활성(import) 또는 비활성(cond = false)으로 specs에 추가
---@param specs table[]
---@param rel_dir string
---@param active boolean
local function add_layer_specs(specs, rel_dir, active)
    local files = find_plugin_files(rel_dir)
    if #files == 0 then
        return
    end

    if active then
        specs[#specs + 1] = { import = "plugins." .. rel_dir:gsub("/", ".") }
    else
        for _, item in ipairs(load_disabled_specs(rel_dir)) do
            specs[#specs + 1] = item
        end
    end
end

--- lazy.nvim setup() 에 전달할 spec 테이블 생성
--- - plugins.common : 항상 로드
--- - plugins.roles.<active_role> : 정상 import / 비활성 role 은 cond = false
--- - plugins.modes.<active_dir>  : 정상 import / 비활성 mode 들은 cond = false
---@return table[]
function M.build_lazy_spec()
    local active_def = M.meta()
    local specs = {
        { import = "plugins.common" },
    }

    -- Role 레이어 (edit / debug)
    for _, role in ipairs(ROLES) do
        add_layer_specs(specs, "roles/" .. role, role == active_def.role)
    end

    -- Mode 고유 레이어 (ft42 / ft42_debug / cpp / cpp_debug)
    for _, def in ipairs(M.MODES) do
        add_layer_specs(specs, "modes/" .. def.dir, def.name == active_def.name)
    end

    return specs
end

--- 저장되지 않은 일반 파일 버퍼 목록 수집
---@return string[]
local function get_unsaved_buffers()
    local ok, ws = pcall(require, "custom.bases.workspace")
    if ok and type(ws.unsaved_buffers) == "function" then
        return ws.unsaved_buffers()
    end

    local list = {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
        local bt = vim.bo[b].buftype
        if vim.bo[b].buflisted and vim.bo[b].modified and (bt == "" or bt == "acwrite") then
            local name = vim.api.nvim_buf_get_name(b)
            list[#list + 1] = name ~= "" and vim.fn.fnamemodify(name, ":~:.") or ("[No Name] #" .. b)
        end
    end
    return list
end

--- 복원할 만한 일반 파일 버퍼가 열려 있는지 확인 (대시보드만 열린 경우 세션 저장 생략)
---@return boolean
local function has_normal_file_buffers()
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted and vim.bo[b].buftype == "" then
            local name = vim.api.nvim_buf_get_name(b)
            if name ~= "" then
                return true
            end
        end
    end
    return false
end

--- 모드 전환 실행 (상태 저장 -> 임시 세션 저장 -> Neovim 0.12 :restart)
---@param target string
---@param opts? { force?: boolean }
function M.switch(target, opts)
    opts = opts or {}
    local raw = vim.trim(tostring(target or ""))
    local resolved = normalize_mode_name(raw)

    if not resolved then
        vim.notify(
            string.format("알 수 없는 모드입니다: '%s'\n사용 가능한 모드: %s", raw, table.concat(M.list(), ", ")),
            vim.log.levels.ERROR,
            { title = "Mode" }
        )
        return false
    end

    if resolved == M.get() and not opts.force then
        vim.notify(
            string.format("이미 '%s' 모드입니다. (강제 재시작: :Mode! %s)", resolved, resolved),
            vim.log.levels.INFO,
            { title = "Mode" }
        )
        return false
    end

    if not opts.force then
        local unsaved = get_unsaved_buffers()
        if #unsaved > 0 then
            vim.notify(
                "저장되지 않은 버퍼가 있어 모드 전환을 취소했습니다 (강제 전환: :Mode! "
                    .. resolved
                    .. "):\n  "
                    .. table.concat(unsaved, "\n  "),
                vim.log.levels.WARN,
                { title = "Mode" }
            )
            return false
        end
    end

    -- 활성 워크스페이스가 있으면 세션 스냅샷 먼저 저장
    local ok_ws, ws = pcall(require, "custom.bases.workspace")
    if ok_ws and ws.current_workspace and type(ws.save_snapshot) == "function" then
        pcall(ws.save_snapshot, ws.current_workspace)
    end

    local ok_write, write_err = write_persisted_mode(resolved)
    if not ok_write then
        vim.notify("모드 상태 저장 실패: " .. tostring(write_err), vim.log.levels.ERROR, { title = "Mode" })
        return false
    end

    -- 부모 셸에서 NVIM_MODE 환경변수로 실행했더라도 :restart 시 새 모드가 우선 적용되도록 갱신
    vim.env.NVIM_MODE = resolved
    current_mode = resolved
    vim.g.nvim_mode = resolved

    if vim.fn.exists(":restart") ~= 2 then
        vim.notify(
            string.format("모드를 '%s' 로 저장했습니다. Neovim을 다시 시작해 주세요.", resolved),
            vim.log.levels.INFO,
            { title = "Mode" }
        )
        return true
    end

    -- 미저장 파일 검사를 통과했으므로 숨겨진 터미널 잡(E948)으로 막히지 않도록 +qall! 사용
    local quit_cmd = "+qall!"
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local sess = session_file_path()

    if has_normal_file_buffers() then
        ensure_state_dir()
        local ok_sess = pcall(vim.cmd, "mksession! " .. vim.fn.fnameescape(sess))
        if ok_sess then
            vim.cmd(string.format("restart %s source %s", quit_cmd, vim.fn.fnameescape(sess)))
            return true
        end
    end

    -- 열린 일반 파일이 없으면 대시보드 스크래치 버퍼 대신 현재 cwd 만 유지한 채 깔끔하게 재시작
    pcall(os.remove, sess)
    vim.cmd(string.format("restart %s cd %s", quit_cmd, vim.fn.fnameescape(cwd)))
    return true
end

--- 같은 도메인 영역 내에서 edit <-> debug 모드 토글 (42 <-> 42_debug, cpp <-> cpp_debug)
---@param opts? { force?: boolean }
function M.toggle_debug(opts)
    local def = M.meta()
    local next_role = (def.role == "debug") and "edit" or "debug"
    local target = mode_by_family_role[def.family] and mode_by_family_role[def.family][next_role]
    if not target then
        vim.notify("전환 대상 모드를 찾을 수 없습니다.", vim.log.levels.ERROR, { title = "Mode" })
        return false
    end
    return M.switch(target, opts)
end

--- 대화형 모드 선택 UI (:Mode 인자 없이 실행 시)
function M.pick()
    local active = M.get()
    vim.ui.select(M.MODES, {
        prompt = string.format("Select Neovim Mode (current: %s)", active),
        format_item = function(def)
            local marker = (def.name == active) and " [active]" or ""
            return string.format("%-10s%s — %s", def.name, marker, def.desc)
        end,
    }, function(choice)
        if choice then
            M.switch(choice.name)
        end
    end)
end

--- lualine 표시용 컴포넌트 문자열 반환
---@return string
function M.statusline()
    local def = M.meta()
    local icon = (def.role == "debug") and "󰃤 " or "󰒓 "
    return icon .. def.label
end

--- :Mode / :ModeToggle 명령어 및 단축키 등록, 재시작 후 임시 세션 파일 정리
function M.setup()
    M.init()

    -- :restart 로 임시 세션을 복원한 뒤 남은 세션 파일 자동 정리
    vim.api.nvim_create_autocmd("VimEnter", {
        group = vim.api.nvim_create_augroup("UserModeSessionCleanup", { clear = true }),
        once = true,
        callback = function()
            local sess = session_file_path()
            if vim.fn.filereadable(sess) == 1 then
                vim.schedule(function()
                    pcall(os.remove, sess)
                end)
            end
        end,
    })

    vim.api.nvim_create_user_command("Mode", function(cmd_opts)
        local arg = vim.trim(cmd_opts.args or "")
        if arg == "" then
            M.pick()
            return
        end
        M.switch(arg, { force = cmd_opts.bang })
    end, {
        nargs = "?",
        bang = true,
        desc = "Neovim 모드 전환 (42 / 42_debug / cpp / cpp_debug) — 인자 생략 시 선택 UI 표시",
        complete = function(arg_lead)
            local matches = {}
            for _, name in ipairs(M.list()) do
                if vim.startswith(name, arg_lead) then
                    matches[#matches + 1] = name
                end
            end
            return matches
        end,
    })

    vim.api.nvim_create_user_command("ModeToggle", function(cmd_opts)
        M.toggle_debug({ force = cmd_opts.bang })
    end, {
        bang = true,
        desc = "현재 영역의 Editing <-> Debug 모드 토글 (42 <-> 42_debug, cpp <-> cpp_debug)",
    })

    vim.keymap.set("n", "<leader>mm", M.pick, {
        silent = true,
        desc = "Mode: 모드 선택 UI 열기",
    })
    vim.keymap.set("n", "<leader>md", function()
        M.toggle_debug()
    end, {
        silent = true,
        desc = "Mode: Edit <-> Debug 모드 즉시 토글",
    })
end

return M
