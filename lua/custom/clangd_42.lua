-- 42 모드 전용 외부 캐시 compile_commands.json 자동 생성 및 clangd 실시간 동기화 모듈
-- - 42 제출용 Git 저장소를 오염시키지 않도록 stdpath("cache")/clangd_42/<project>/ 에만 생성
-- - clangd 의 --compile-commands-dir 옵션과 결합하여 compile_commands.json 과 .cache/clangd/index 모두 외부 캐시에 격리
-- - bear 설치나 사전 make 실행 없이도 프로젝트 전체 .c / .h 를 인덱싱하여 gd(.c 정의) 와 gD(.h 선언) 를 정확히 분리
local M = {}

local uv = vim.uv or vim.loop

local MAX_SCAN_DEPTH = 5
local MAX_SCAN_DIRS = 300
local MAX_C_FILES = 1000
local MAX_MAKEFILE_BYTES = 65536

local IGNORED_DIRS = {
    [".git"] = true,
    [".cache"] = true,
    [".vscode"] = true,
    [".idea"] = true,
    [".zed"] = true,
    [".venv"] = true,
    ["venv"] = true,
    ["__pycache__"] = true,
    [".pytest_cache"] = true,
    [".ruff_cache"] = true,
    ["node_modules"] = true,
    ["build"] = true,
    ["CMakeFiles"] = true,
    ["obj"] = true,
    ["objs"] = true,
    [".obj"] = true,
    [".objs"] = true,
}

local VENDOR_SKIP_SUBDIRS = {
    ["test"] = true,
    ["tests"] = true,
    ["example"] = true,
    ["examples"] = true,
    ["doc"] = true,
    ["docs"] = true,
    ["tools"] = true,
}

local HEADER_DIR_NAMES = {
    ["include"] = true,
    ["includes"] = true,
    ["inc"] = true,
    ["hdr"] = true,
    ["hdrs"] = true,
    ["headers"] = true,
}

local MAKEFILE_NAMES = { "Makefile", "makefile", "GNUmakefile" }

local last_json_by_root = {}
local debounce_timer = nil

local function get_homedir()
    local home = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or ""
    return home ~= "" and vim.fs.normalize(home) or ""
end

local function is_stop_dir(dir)
    if not dir or dir == "" then
        return true
    end
    local norm = vim.fs.normalize(dir)
    if norm == "/" or norm == "/tmp" or norm == "/var/tmp" or norm:match("^%a:/?$") then
        return true
    end
    local home = get_homedir()
    if home ~= "" and norm == home then
        return true
    end
    return false
end

local function dir_has_makefile(dir)
    for _, name in ipairs(MAKEFILE_NAMES) do
        local st = uv.fs_stat(dir .. "/" .. name)
        if st and st.type == "file" then
            return dir .. "/" .. name
        end
    end
    return nil
end

local function has_manual_cdb(dir)
    local cc = uv.fs_stat(dir .. "/compile_commands.json")
    if cc and cc.type == "file" then
        return true
    end
    local cf = uv.fs_stat(dir .. "/compile_flags.txt")
    if cf and cf.type == "file" then
        return true
    end
    return false
end

local function is_vendor_dir(name)
    local lower = name:lower()
    return lower == "mlx" or vim.startswith(lower, "minilibx") or lower == "mlx42"
end

--- 버퍼 번호 또는 파일/폴더 경로로부터 42 C 프로젝트 루트 경로 결정
--- - libft/Makefile 같은 하위 라이브러리나 서브모듈(.git 파일)에 갇히지 않고 최상위 프로젝트 Makefile 루트로 통합
--- - 상위 모노레포(.git 디렉터리만 있고 루트 Makefile 없음)나 Piscine(ex00/, ex01/) 구조도 각각 독립 루트로 분리
---@param bufnr_or_path integer|string|nil
---@return string?
function M.resolve_root(bufnr_or_path)
    local start_dir
    if type(bufnr_or_path) == "string" and bufnr_or_path ~= "" then
        local st = uv.fs_stat(bufnr_or_path)
        if st and st.type == "directory" then
            start_dir = bufnr_or_path
        else
            start_dir = vim.fn.fnamemodify(bufnr_or_path, ":p:h")
        end
    else
        local bufnr = (type(bufnr_or_path) == "number" and bufnr_or_path > 0) and bufnr_or_path
            or vim.api.nvim_get_current_buf()
        local fname = vim.api.nvim_buf_is_valid(bufnr) and vim.api.nvim_buf_get_name(bufnr) or ""
        start_dir = (fname ~= "") and vim.fn.fnamemodify(fname, ":p:h") or vim.fn.getcwd(0)
    end

    if not start_dir or start_dir == "" then
        return nil
    end
    start_dir = vim.fs.normalize(start_dir)
    while start_dir and start_dir ~= "/" and not uv.fs_stat(start_dir) do
        local parent = vim.fs.dirname(start_dir)
        if not parent or parent == start_dir then
            break
        end
        start_dir = parent
    end

    if is_stop_dir(start_dir) then
        return start_dir
    end

    local highest_makefile_dir = nil
    local dir = start_dir

    while dir and not is_stop_dir(dir) do
        if has_manual_cdb(dir) then
            return dir
        end
        if dir_has_makefile(dir) then
            highest_makefile_dir = dir
        end

        -- 실제 최상위 Git 저장소(.git 디렉터리)에 도달하면 더 상위 폴더로는 올라가지 않음
        -- (libft 서브모듈은 .git 이 파일이므로 통과하여 상위 프로젝트 루트까지 정상 탐색)
        local git_stat = uv.fs_stat(dir .. "/.git")
        if git_stat and git_stat.type == "directory" then
            break
        end

        local parent = vim.fs.dirname(dir)
        if not parent or parent == dir then
            break
        end
        dir = parent
    end

    return highest_makefile_dir or start_dir
end

--- 프로젝트 루트에 대응하는 외부 캐시 디렉터리 경로 반환
---@param root string
---@return string
function M.cache_dir_for_root(root)
    local norm = vim.fs.normalize(root)
    local base = vim.fn.fnamemodify(norm, ":t"):gsub("[^%w_%-]", "_")
    if base == "" then
        base = "project"
    end
    local hash = vim.fn.sha256(norm):sub(1, 12)
    return vim.fs.joinpath(vim.fn.stdpath("cache"), "clangd_42", base .. "_" .. hash)
end

--- Makefile 에 명시된 리터럴 -I / -D 플래그 보조 추출 ($(VAR) 등 미확장 변수는 제외)
---@param root string
---@return string[] extra_inc_dirs, string[] defines
local function parse_makefile_flags(root)
    local mf_path = dir_has_makefile(root)
    if not mf_path then
        return {}, {}
    end
    local st = uv.fs_stat(mf_path)
    if not st or st.size > MAX_MAKEFILE_BYTES then
        return {}, {}
    end
    local f = io.open(mf_path, "r")
    if not f then
        return {}, {}
    end
    local content = f:read("*a")
    f:close()
    if not content or content == "" then
        return {}, {}
    end

    -- 줄 끝 역슬래시(\) 개행 병합 및 주석(#) 제거
    content = content:gsub("\\\r?\n", " ")
    local inc_dirs = {}
    local inc_seen = {}
    local defines = {}
    local def_seen = {}

    for raw_line in content:gmatch("[^\r\n]+") do
        local line = raw_line:gsub("#.*$", "")
        for inc in line:gmatch("%-I([^%s$()\"']+)") do
            local resolved = vim.startswith(inc, "/") and inc or (root .. "/" .. inc)
            resolved = vim.fs.normalize(resolved)
            if not inc_seen[resolved] and vim.fn.isdirectory(resolved) == 1 then
                inc_seen[resolved] = true
                inc_dirs[#inc_dirs + 1] = resolved
            end
        end

        for def in line:gmatch("%-D([%a_][%w_]*=?[^%s$()\"']*)") do
            local flag = "-D" .. def
            if not def_seen[flag] then
                def_seen[flag] = true
                defines[#defines + 1] = flag
            end
        end
    end

    table.sort(inc_dirs)
    table.sort(defines)
    return inc_dirs, defines
end

--- 프로젝트 트리 스캔 (.c 소스 파일 목록 및 .h 포함 헤더 디렉터리 자동 수집)
---@param root string
---@return { path: string, vendor: boolean }[] c_files, string[] include_dirs, string[] defines
local function scan_project(root)
    local c_files = {}
    local inc_set = { [root] = true }
    local other_incs = {}
    local scanned_dirs = 0

    local function add_inc(dir)
        local norm = vim.fs.normalize(dir)
        if not inc_set[norm] then
            inc_set[norm] = true
            other_incs[#other_incs + 1] = norm
        end
    end

    local mf_incs, defines = parse_makefile_flags(root)
    for _, d in ipairs(mf_incs) do
        add_inc(d)
    end

    local function walk(dir, depth, in_vendor)
        if depth > MAX_SCAN_DEPTH or scanned_dirs >= MAX_SCAN_DIRS or #c_files >= MAX_C_FILES then
            return
        end
        local handle = uv.fs_scandir(dir)
        if not handle then
            return
        end
        scanned_dirs = scanned_dirs + 1

        local subdirs = {}
        local has_header = false

        while true do
            local name, typ = uv.fs_scandir_next(handle)
            if not name then
                break
            end
            if not typ then
                local st = uv.fs_stat(dir .. "/" .. name)
                typ = st and st.type or nil
            end

            if typ == "file" then
                if name:sub(-2) == ".c" then
                    if #c_files < MAX_C_FILES then
                        c_files[#c_files + 1] = {
                            path = vim.fs.normalize(dir .. "/" .. name),
                            vendor = in_vendor,
                        }
                    end
                elseif name:sub(-2) == ".h" then
                    has_header = true
                end
            elseif typ == "directory" then
                local skip = IGNORED_DIRS[name]
                    or name:sub(-5) == ".dSYM"
                    or (in_vendor and VENDOR_SKIP_SUBDIRS[name:lower()])
                if not skip then
                    subdirs[#subdirs + 1] = name
                end
            end
        end

        if has_header then
            add_inc(dir)
        end

        for _, name in ipairs(subdirs) do
            local full_sub = dir .. "/" .. name
            if HEADER_DIR_NAMES[name:lower()] then
                add_inc(full_sub)
            end
            walk(full_sub, depth + 1, in_vendor or is_vendor_dir(name))
        end
    end

    walk(root, 1, false)

    table.sort(c_files, function(a, b)
        return a.path < b.path
    end)
    table.sort(other_incs)

    local include_dirs = { root }
    for _, d in ipairs(other_incs) do
        include_dirs[#include_dirs + 1] = d
    end

    return c_files, include_dirs, defines
end

--- .h 단독 열람 및 미등록 파일용 fallbackFlags 동적 구성
---@param root string?
---@return string[]
function M.build_fallback_flags(root)
    local flags = {
        "-xc",
        "-Wall",
        "-Wextra",
        "-Werror",
    }

    if not root or is_stop_dir(root) then
        vim.list_extend(flags, { "-Iinclude", "-Iincludes", "-Iinc", "-I." })
        return flags
    end

    local norm_root = vim.fs.normalize(root)
    local _, include_dirs, defines = scan_project(norm_root)
    for _, def in ipairs(defines) do
        flags[#flags + 1] = def
    end
    for _, inc in ipairs(include_dirs) do
        flags[#flags + 1] = "-I" .. inc
    end
    return flags
end

local function notify_clangd_cdb_changed(root, cc_path)
    local norm_root = vim.fs.normalize(root)
    for _, client in ipairs(vim.lsp.get_clients({ name = "clangd" })) do
        local c_root = client.config and client.config.root_dir and vim.fs.normalize(client.config.root_dir) or nil
        if not c_root or c_root == norm_root then
            pcall(function()
                client:notify("workspace/didChangeWatchedFiles", {
                    changes = {
                        { uri = vim.uri_from_fname(cc_path), type = 2 },
                    },
                })
            end)
        end
    end
end

local function read_file_str(path)
    local f = io.open(path, "r")
    if not f then
        return nil
    end
    local data = f:read("*a")
    f:close()
    return data
end

local function write_file_atomic(path, content)
    local tmp = path .. ".tmp"
    local f = io.open(tmp, "w")
    if f then
        f:write(content)
        f:close()
        local ok = uv.fs_rename(tmp, path)
        if ok then
            return true
        end
        pcall(uv.fs_unlink, tmp)
    end

    local direct = io.open(path, "w")
    if not direct then
        return false
    end
    direct:write(content)
    direct:close()
    return true
end

--- 외부 캐시에 compile_commands.json 생성/갱신 (루트에 사용자 compile_commands.json 이 이미 있으면 nil 반환)
---@param root string?
---@param opts? { force?: boolean, notify?: boolean }
---@return string? cache_dir, boolean updated, integer c_count, integer inc_count
function M.ensure_compile_commands(root, opts)
    opts = opts or {}
    if not root or root == "" then
        return nil, false, 0, 0
    end
    local norm_root = vim.fs.normalize(root)
    if is_stop_dir(norm_root) or has_manual_cdb(norm_root) then
        return nil, false, 0, 0
    end

    local c_files, include_dirs, defines = scan_project(norm_root)
    local cc_bin = (vim.fn.executable("cc") == 1 and "cc")
        or (vim.fn.executable("clang") == 1 and "clang")
        or "gcc"

    local inc_flags = {}
    for _, dir in ipairs(include_dirs) do
        inc_flags[#inc_flags + 1] = "-I" .. dir
    end

    local entries = {}
    for _, item in ipairs(c_files) do
        local args = { cc_bin, "-xc" }
        if item.vendor then
            args[#args + 1] = "-w"
        else
            args[#args + 1] = "-Wall"
            args[#args + 1] = "-Wextra"
            args[#args + 1] = "-Werror"
        end
        for _, def in ipairs(defines) do
            args[#args + 1] = def
        end
        for _, inc in ipairs(inc_flags) do
            args[#args + 1] = inc
        end
        args[#args + 1] = "-c"
        args[#args + 1] = item.path

        entries[#entries + 1] = {
            directory = norm_root,
            file = item.path,
            arguments = args,
        }
    end

    local json_str = (#entries == 0) and "[]\n" or (vim.json.encode(entries) .. "\n")
    local cache_dir = M.cache_dir_for_root(norm_root)
    local cc_path = vim.fs.joinpath(cache_dir, "compile_commands.json")

    if not opts.force then
        if last_json_by_root[norm_root] == json_str and vim.fn.filereadable(cc_path) == 1 then
            return cache_dir, false, #c_files, #include_dirs
        end
        local existing = read_file_str(cc_path)
        if existing == json_str then
            last_json_by_root[norm_root] = json_str
            return cache_dir, false, #c_files, #include_dirs
        end
    end

    vim.fn.mkdir(cache_dir, "p")
    if not write_file_atomic(cc_path, json_str) then
        return nil, false, #c_files, #include_dirs
    end

    last_json_by_root[norm_root] = json_str
    if opts.notify then
        notify_clangd_cdb_changed(norm_root, cc_path)
    end
    return cache_dir, true, #c_files, #include_dirs
end

local function schedule_refresh(target)
    if debounce_timer then
        pcall(function()
            debounce_timer:stop()
            debounce_timer:close()
        end)
        debounce_timer = nil
    end

    debounce_timer = vim.defer_fn(function()
        debounce_timer = nil
        local root = M.resolve_root(target)
        if root then
            M.ensure_compile_commands(root, { notify = true })
        end
    end, 100)
end

--- 자동 갱신 autocmd 및 수동 동기화 명령(:Clangd42Sync) 등록
function M.setup()
    local group = vim.api.nvim_create_augroup("UserClangd42Cache", { clear = true })

    -- 새 .c/.h/Makefile 열기 또는 저장 시 변경분이 있으면 외부 캐시 compile_commands.json 즉시 갱신
    vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
        group = group,
        pattern = { "*.c", "*.h", "Makefile", "makefile", "GNUmakefile" },
        callback = function(ev)
            if not vim.api.nvim_buf_is_valid(ev.buf) or vim.bo[ev.buf].buftype ~= "" then
                return
            end
            local root = M.resolve_root(ev.buf)
            if root then
                M.ensure_compile_commands(root, { notify = true })
            end
        end,
    })

    -- mini.files 에서 파일 일괄 생성/삭제/이동/이름변경 시 디바운스 갱신
    vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = {
            "MiniFilesActionCreate",
            "MiniFilesActionDelete",
            "MiniFilesActionRename",
            "MiniFilesActionMove",
            "MiniFilesActionCopy",
        },
        callback = function(ev)
            local path = ev.data and (ev.data.to or ev.data.from) or nil
            schedule_refresh(path)
        end,
    })

    vim.api.nvim_create_user_command("Clangd42Sync", function()
        local root = M.resolve_root(0)
        if not root or is_stop_dir(root) then
            vim.notify("유효한 42 프로젝트 경로가 아닙니다.", vim.log.levels.WARN, { title = "clangd (42)" })
            return
        end
        if has_manual_cdb(root) then
            vim.notify(
                "프로젝트 루트에 직접 생성된 compile_commands.json 을 사용 중입니다: " .. root,
                vim.log.levels.INFO,
                { title = "clangd (42)" }
            )
            return
        end
        local cache_dir, _, c_count, inc_count = M.ensure_compile_commands(root, { force = true, notify = true })
        if cache_dir then
            vim.notify(
                string.format(
                    "42 외부 캐시 동기화 완료 (.c %d개, -I %d개)\n%s",
                    c_count,
                    inc_count,
                    vim.fn.fnamemodify(cache_dir, ":~")
                ),
                vim.log.levels.INFO,
                { title = "clangd (42)" }
            )
        end
    end, { desc = "42 모드 외부 캐시 compile_commands.json 강제 재생성 및 clangd 동기화" })
end

return M
