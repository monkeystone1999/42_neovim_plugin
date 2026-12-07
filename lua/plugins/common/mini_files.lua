local MAX_BRACE_EXPAND = 200

local function split_top_level_tokens(input)
    local tokens = {}
    local buf = {}
    local depth = 0

    for i = 1, #input do
        local ch = input:sub(i, i)
        if ch == "{" then
            depth = depth + 1
            buf[#buf + 1] = ch
        elseif ch == "}" then
            if depth > 0 then
                depth = depth - 1
            end
            buf[#buf + 1] = ch
        elseif ch:match("%s") and depth == 0 then
            if #buf > 0 then
                tokens[#tokens + 1] = table.concat(buf)
                buf = {}
            end
        else
            buf[#buf + 1] = ch
        end
    end
    if #buf > 0 then
        tokens[#tokens + 1] = table.concat(buf)
    end
    return tokens
end

local function find_first_brace_pair(str)
    local open_idx = str:find("{", 1, true)
    if not open_idx then
        return nil, nil
    end
    local depth = 0
    for i = open_idx, #str do
        local ch = str:sub(i, i)
        if ch == "{" then
            depth = depth + 1
        elseif ch == "}" then
            depth = depth - 1
            if depth == 0 then
                return open_idx, i
            end
        end
    end
    return nil, nil
end

local function split_top_level_commas(str)
    local parts = {}
    local start_idx = 1
    local depth = 0
    local found_comma = false

    for i = 1, #str do
        local ch = str:sub(i, i)
        if ch == "{" then
            depth = depth + 1
        elseif ch == "}" then
            depth = depth - 1
        elseif ch == "," and depth == 0 then
            found_comma = true
            parts[#parts + 1] = vim.trim(str:sub(start_idx, i - 1))
            start_idx = i + 1
        end
    end

    if not found_comma then
        return nil
    end
    parts[#parts + 1] = vim.trim(str:sub(start_idx))
    return parts
end

local function parse_range_expr(inner)
    -- 숫자 범위: {00..05}, {1..10..2}, {5..1}
    local s1, s2, s3 = inner:match("^(-?%d+)%.%.(-?%d+)%.%.(-?%d+)$")
    if not s1 then
        s1, s2 = inner:match("^(-?%d+)%.%.(-?%d+)$")
    end
    if s1 and s2 then
        local n1, n2 = tonumber(s1), tonumber(s2)
        local step = s3 and math.abs(tonumber(s3)) or 1
        if not n1 or not n2 or step == 0 then
            return nil
        end
        local dir = n1 <= n2 and 1 or -1
        local count = math.floor(math.abs(n2 - n1) / step) + 1
        if count > MAX_BRACE_EXPAND then
            return nil, string.format("확장 결과가 너무 많습니다 (최대 %d개).", MAX_BRACE_EXPAND)
        end

        local has_pad = (s1:match("^-?0%d+") ~= nil) or (s2:match("^-?0%d+") ~= nil)
        local pad_width = has_pad and math.max(#s1:gsub("^-", ""), #s2:gsub("^-", "")) or 0

        local res = {}
        local cur = n1
        for _ = 1, count do
            if has_pad then
                if cur < 0 then
                    res[#res + 1] = "-" .. string.format("%0" .. pad_width .. "d", math.abs(cur))
                else
                    res[#res + 1] = string.format("%0" .. pad_width .. "d", cur)
                end
            else
                res[#res + 1] = tostring(cur)
            end
            cur = cur + dir * step
        end
        return res
    end

    -- 알파벳 범위: {a..e}, {e..a}, {A..F..2}
    local c1, c2, c3 = inner:match("^(%a)%.%.(%a)%.%.(%d+)$")
    if not c1 then
        c1, c2 = inner:match("^(%a)%.%.(%a)$")
    end
    if c1 and c2 then
        local both_lower = (c1:match("^%l$") ~= nil and c2:match("^%l$") ~= nil)
        local both_upper = (c1:match("^%u$") ~= nil and c2:match("^%u$") ~= nil)
        if not (both_lower or both_upper) then
            return nil
        end
        local b1, b2 = string.byte(c1), string.byte(c2)
        local step = c3 and tonumber(c3) or 1
        if step == 0 then
            return nil
        end
        local dir = b1 <= b2 and 1 or -1
        local res = {}
        local cur = b1
        while (dir > 0 and cur <= b2) or (dir < 0 and cur >= b2) do
            res[#res + 1] = string.char(cur)
            cur = cur + dir * step
        end
        return res
    end

    return nil
end

local function expand_single_token(str)
    local open_idx, close_idx = find_first_brace_pair(str)
    if not open_idx then
        return { str }
    end

    local prefix = str:sub(1, open_idx - 1)
    local inner = str:sub(open_idx + 1, close_idx - 1)
    local suffix = str:sub(close_idx + 1)

    local suffix_list, suffix_err = expand_single_token(suffix)
    if not suffix_list then
        return nil, suffix_err
    end

    local branches = split_top_level_commas(inner)
    local literal_wrap = false
    if not branches then
        local range_vals, range_err = parse_range_expr(inner)
        if range_err then
            return nil, range_err
        end
        if range_vals then
            branches = range_vals
        else
            -- 콤마나 범위가 아닌 {foo} 형태는 중괄호를 리터럴로 유지
            branches = { inner }
            literal_wrap = true
        end
    end

    local out = {}
    for _, branch in ipairs(branches) do
        local expanded_branch, branch_err = expand_single_token(branch)
        if not expanded_branch then
            return nil, branch_err
        end
        for _, b in ipairs(expanded_branch) do
            local mid = literal_wrap and ("{" .. b .. "}") or b
            for _, s in ipairs(suffix_list) do
                out[#out + 1] = prefix .. mid .. s
                if #out > MAX_BRACE_EXPAND then
                    return nil, string.format("확장 결과가 너무 많습니다 (최대 %d개).", MAX_BRACE_EXPAND)
                end
            end
        end
    end

    return out
end

local function expand_brace_patterns(input)
    local trimmed = vim.trim(input or "")
    if trimmed == "" then
        return nil, "입력된 패턴이 비어 있습니다."
    end

    local tokens = split_top_level_tokens(trimmed)
    local results = {}
    local seen = {}

    for _, token in ipairs(tokens) do
        local expanded, err = expand_single_token(token)
        if not expanded then
            return nil, err
        end
        for _, item in ipairs(expanded) do
            if item ~= "" and not seen[item] then
                seen[item] = true
                results[#results + 1] = item
                if #results > MAX_BRACE_EXPAND then
                    return nil, string.format("확장 결과가 너무 많습니다 (최대 %d개).", MAX_BRACE_EXPAND)
                end
            end
        end
    end

    if #results == 0 then
        return nil, "생성할 파일명이 없습니다."
    end
    return results
end

local function get_harpoon_items()
    local ok, harpoon = pcall(require, "harpoon")
    if not ok then
        return nil, {}
    end
    local list = harpoon:list()
    if not list then
        return harpoon, {}
    end
    local items = {}
    for idx = 1, list:length() do
        local item = list:get(idx)
        if item and item.value and item.value ~= "" then
            table.insert(items, { index = idx, value = item.value })
        end
    end
    return harpoon, items
end

local function get_base_normal_win()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
            return win
        end
    end
    return nil
end

local harpoon_win = nil
local harpoon_buf = nil
local switching_to_harpoon = false
local saved_target_win = nil
local saved_mf_path = nil

local function close_harpoon_panel()
    if harpoon_win and vim.api.nvim_win_is_valid(harpoon_win) then
        pcall(vim.api.nvim_win_close, harpoon_win, true)
    end
    harpoon_win = nil
    harpoon_buf = nil
end

local function open_harpoon_panel()
    close_harpoon_panel()

    if vim.o.columns < 70 then
        return
    end

    local harpoon, items = get_harpoon_items()
    if not harpoon or #items == 0 then
        return
    end

    local side_w = math.min(38, math.max(24, math.floor(vim.o.columns * 0.25)))
    local side_h = math.min(25, math.max(8, vim.o.lines - vim.o.cmdheight - 5))
    local side_col = math.max(1, vim.o.columns - side_w - 2)
    local side_row = 1

    local h_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[h_buf].bufhidden = "wipe"
    vim.bo[h_buf].buftype = "nofile"
    vim.bo[h_buf].swapfile = false
    vim.bo[h_buf].filetype = "harpoon"

    local h_win = vim.api.nvim_open_win(h_buf, false, {
        relative = "editor",
        row = side_row,
        col = side_col,
        width = side_w,
        height = side_h,
        style = "minimal",
        border = "rounded",
        title = " Harpoon ",
        title_pos = "center",
        footer = " <CR>/C-v/C-s: Open | dd: Del | <Tab> ",
        footer_pos = "center",
        zindex = 50,
    })
    vim.wo[h_win].cursorline = true
    vim.wo[h_win].number = false
    vim.wo[h_win].relativenumber = false

    harpoon_win = h_win
    harpoon_buf = h_buf

    local function restore_target_win(need_normal_win)
        local target = saved_target_win
        if not target or not vim.api.nvim_win_is_valid(target) then
            target = get_base_normal_win()
        elseif need_normal_win and vim.api.nvim_win_get_config(target).relative ~= "" then
            pcall(function()
                require("custom.dashboard.dashboard").close()
            end)
            target = get_base_normal_win()
        end
        if target and vim.api.nvim_win_is_valid(target) then
            vim.api.nvim_set_current_win(target)
        end
    end

    local function close_all()
        switching_to_harpoon = false
        close_harpoon_panel()
        local ok_mf, mf = pcall(require, "mini.files")
        if ok_mf then
            pcall(mf.close)
        end
        restore_target_win(false)
    end

    local function render_harpoon()
        local _, current_items = get_harpoon_items()
        items = current_items
        if #items == 0 then
            close_harpoon_panel()
            restore_target_win(false)
            return
        end

        local lines = {}
        for _, entry in ipairs(items) do
            table.insert(lines, string.format(" %d. %s", entry.index, entry.value))
        end
        vim.bo[h_buf].modifiable = true
        vim.api.nvim_buf_set_lines(h_buf, 0, -1, false, lines)
        vim.bo[h_buf].modifiable = false
    end

    render_harpoon()

    local function select_harpoon(slot_idx, select_opts)
        local need_normal = select_opts and (select_opts.vsplit or select_opts.split)
        switching_to_harpoon = false
        close_harpoon_panel()
        local ok_mf, mf = pcall(require, "mini.files")
        if ok_mf then
            pcall(mf.close)
        end
        restore_target_win(need_normal)
        harpoon:list():select(slot_idx, select_opts)
    end

    local h_opts = { buffer = h_buf, silent = true, nowait = true }

    -- Harpoon -> mini.files 포커스 복귀 (<Tab>)
    vim.keymap.set("n", "<Tab>", function()
        local reopen_path = saved_mf_path
        close_harpoon_panel()
        restore_target_win(false)
        local ok_mf, mf = pcall(require, "mini.files")
        if ok_mf then
            local target_path = (reopen_path and (vim.uv or vim.loop).fs_stat(reopen_path))
                and reopen_path
                or vim.fn.getcwd(0)
            mf.open(target_path, false)
        end
    end, h_opts)

    local function open_current_harpoon(select_opts)
        if not vim.api.nvim_win_is_valid(h_win) then
            return
        end
        local row = vim.api.nvim_win_get_cursor(h_win)[1]
        local entry = items[row]
        if entry then
            select_harpoon(entry.index, select_opts)
        end
    end

    vim.keymap.set("n", "<CR>", function()
        open_current_harpoon()
    end, h_opts)

    vim.keymap.set("n", "<C-v>", function()
        open_current_harpoon({ vsplit = true })
    end, h_opts)

    vim.keymap.set("n", "<C-s>", function()
        open_current_harpoon({ split = true })
    end, h_opts)

    for n = 1, 9 do
        vim.keymap.set("n", tostring(n), function()
            for _, entry in ipairs(items) do
                if entry.index == n then
                    select_harpoon(n)
                    return
                end
            end
        end, h_opts)
    end

    vim.keymap.set("n", "dd", function()
        if not vim.api.nvim_win_is_valid(h_win) then
            return
        end
        local row = vim.api.nvim_win_get_cursor(h_win)[1]
        local entry = items[row]
        if entry then
            harpoon:list():remove_at(entry.index)
            render_harpoon()
        end
    end, h_opts)

    vim.keymap.set("n", "q", close_all, h_opts)
    vim.keymap.set("n", "<Esc>", close_all, h_opts)
end

local function toggle_mini_files()
    local MiniFiles = require("mini.files")
    if MiniFiles.close() then
        return
    end
    if harpoon_win and vim.api.nvim_win_is_valid(harpoon_win) then
        close_harpoon_panel()
        return
    end
    local buf_name = vim.api.nvim_buf_get_name(0)
    if vim.bo.buftype == "" and buf_name ~= "" and (vim.uv or vim.loop).fs_stat(buf_name) then
        MiniFiles.open(buf_name, true)
    else
        MiniFiles.open(vim.fn.getcwd(0), true)
    end
end

return {
    "echasnovski/mini.files",
    version = false,
    lazy = false,
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
        local MiniFiles = require("mini.files")

        local show_dotfiles = true
        local filter_show = function(_)
            return true
        end
        local filter_hide = function(fs_entry)
            return not vim.startswith(fs_entry.name, ".")
        end

        MiniFiles.setup({
            content = {
                filter = filter_show,
            },
            mappings = {
                close = "q",
                go_in = "l",
                go_in_plus = "<CR>",
                go_out = "h",
                go_out_plus = "H",
                mark_goto = "'",
                mark_set = "m",
                reset = "<BS>",
                reveal_cwd = "@",
                show_help = "g?",
                synchronize = "=",
                trim_left = "<",
                trim_right = ">",
            },
            options = {
                permanent_delete = false,
                use_as_default_explorer = true,
            },
            windows = {
                max_number = math.huge,
                preview = true,
                width_focus = 35,
                width_nofocus = 18,
                width_preview = 45,
            },
        })

        local augroup = vim.api.nvim_create_augroup("UserMiniFiles", { clear = true })

        local function map_split(buf_id, lhs, cmd_str, desc)
            vim.keymap.set("n", lhs, function()
                local fs_entry = MiniFiles.get_fs_entry()
                if not fs_entry or fs_entry.fs_type ~= "file" then
                    MiniFiles.go_in()
                    return
                end

                local state = MiniFiles.get_explorer_state()
                local cur_target = state and state.target_window
                if not cur_target or not vim.api.nvim_win_is_valid(cur_target) then
                    cur_target = get_base_normal_win()
                elseif vim.api.nvim_win_get_config(cur_target).relative ~= "" then
                    pcall(function()
                        require("custom.dashboard.dashboard").close()
                    end)
                    cur_target = get_base_normal_win()
                end
                if not cur_target or not vim.api.nvim_win_is_valid(cur_target) then
                    return
                end

                local new_target = vim.api.nvim_win_call(cur_target, function()
                    vim.cmd(cmd_str)
                    return vim.api.nvim_get_current_win()
                end)
                MiniFiles.set_target_window(new_target)
                MiniFiles.go_in({ close_on_file = true })
            end, { buffer = buf_id, silent = true, desc = desc })
        end

        -- 플로팅 창 스타일(rounded 테두리 + 대시보드 위 zindex)
        vim.api.nvim_create_autocmd("User", {
            group = augroup,
            pattern = "MiniFilesWindowOpen",
            callback = function(args)
                local win_id = args.data.win_id
                local config = vim.api.nvim_win_get_config(win_id)
                config.border = "rounded"
                config.zindex = 50
                vim.api.nvim_win_set_config(win_id, config)
            end,
        })

        -- mini.files 버퍼별 추가 키맵 (분할 열기, 숨김 토글, cd/tcd, Esc 닫기, Harpoon 전환)
        vim.api.nvim_create_autocmd("User", {
            group = augroup,
            pattern = "MiniFilesBufferCreate",
            callback = function(args)
                local buf_id = args.data.buf_id

                map_split(buf_id, "<C-v>", "belowright vertical split", "mini.files: 수직 분할로 열기")
                map_split(buf_id, "<C-s>", "belowright horizontal split", "mini.files: 수평 분할로 열기")
                map_split(buf_id, "<C-t>", "tab split", "mini.files: 새 탭으로 열기")

                vim.keymap.set("n", "<Esc>", function()
                    MiniFiles.close()
                end, { buffer = buf_id, silent = true, nowait = true, desc = "mini.files: 닫기" })

                vim.keymap.set("n", "-", function()
                    MiniFiles.go_out()
                end, { buffer = buf_id, silent = true, desc = "mini.files: 상위 디렉터리" })

                vim.keymap.set("n", "_", function()
                    MiniFiles.open(vim.fn.getcwd(0), false)
                end, { buffer = buf_id, silent = true, desc = "mini.files: 현재 작업 디렉터리(cwd) 열기" })

                vim.keymap.set("n", "<C-l>", function()
                    MiniFiles.refresh()
                end, { buffer = buf_id, silent = true, desc = "mini.files: 새로고침" })

                vim.keymap.set("n", "g.", function()
                    show_dotfiles = not show_dotfiles
                    local new_filter = show_dotfiles and filter_show or filter_hide
                    MiniFiles.refresh({ content = { filter = new_filter } })
                end, { buffer = buf_id, silent = true, desc = "mini.files: 숨김 파일 토글" })

                -- zsh 스타일 브레이스 확장 일괄 생성 + 자동 동기화 (ga: 입력창, ge: 현재 줄 제자리 확장)
                vim.keymap.set("n", "ga", function()
                    vim.ui.input({ prompt = "Create (brace expand): " }, function(input)
                        if not input or vim.trim(input) == "" then
                            return
                        end
                        if not vim.api.nvim_buf_is_valid(buf_id) then
                            return
                        end

                        local expanded, err = expand_brace_patterns(input)
                        if not expanded then
                            vim.notify(err, vim.log.levels.WARN, { title = "mini.files" })
                            return
                        end

                        local cur_lines = vim.api.nvim_buf_get_lines(buf_id, 0, -1, false)
                        if #cur_lines == 1 and cur_lines[1] == "" then
                            vim.api.nvim_buf_set_lines(buf_id, 0, 1, false, expanded)
                        else
                            vim.api.nvim_buf_set_lines(buf_id, -1, -1, false, expanded)
                        end

                        vim.schedule(function()
                            if MiniFiles.get_explorer_state() then
                                MiniFiles.synchronize()
                            end
                        end)
                    end)
                end, { buffer = buf_id, silent = true, desc = "mini.files: 브레이스 확장 일괄 생성 (자동 동기화)" })

                vim.keymap.set("n", "ge", function()
                    if not vim.api.nvim_buf_is_valid(buf_id) then
                        return
                    end
                    local row = vim.api.nvim_win_get_cursor(0)[1]
                    local line = vim.api.nvim_buf_get_lines(buf_id, row - 1, row, false)[1] or ""
                    if line:match("^/%d+") then
                        vim.notify(
                            "기존 파일 줄이 아니라 새로 입력한 패턴 줄에서 ge 를 실행해 주세요.",
                            vim.log.levels.WARN,
                            { title = "mini.files" }
                        )
                        return
                    end

                    local expanded, err = expand_brace_patterns(line)
                    if not expanded then
                        vim.notify(err, vim.log.levels.WARN, { title = "mini.files" })
                        return
                    end

                    vim.api.nvim_buf_set_lines(buf_id, row - 1, row, false, expanded)
                    MiniFiles.synchronize()
                end, { buffer = buf_id, silent = true, desc = "mini.files: 현재 줄 브레이스 확장 (자동 동기화)" })

                local function set_dir(cmd)
                    local fs_entry = MiniFiles.get_fs_entry()
                    if not fs_entry then
                        return
                    end
                    local dir = fs_entry.fs_type == "directory" and fs_entry.path
                        or vim.fs.dirname(fs_entry.path)
                    if dir and vim.fn.isdirectory(dir) == 1 then
                        vim.cmd[cmd](dir)
                        vim.notify(cmd .. ": " .. dir, vim.log.levels.INFO, { title = "mini.files" })
                    end
                end

                vim.keymap.set("n", "`", function()
                    set_dir("cd")
                end, { buffer = buf_id, silent = true, desc = "mini.files: 현재 폴더로 cd" })

                vim.keymap.set("n", "~", function()
                    set_dir("tcd")
                end, { buffer = buf_id, silent = true, desc = "mini.files: 현재 폴더로 tcd" })

                -- mini.files -> Harpoon 사이드 패널 포커스 전환 (<Tab>)
                vim.keymap.set("n", "<Tab>", function()
                    if not (harpoon_win and vim.api.nvim_win_is_valid(harpoon_win)) then
                        return
                    end
                    local state = MiniFiles.get_explorer_state()
                    saved_target_win = state and state.target_window or saved_target_win
                    local entry = MiniFiles.get_fs_entry()
                    saved_mf_path = (entry and entry.path) or MiniFiles.get_latest_path()
                    switching_to_harpoon = true
                    vim.api.nvim_set_current_win(harpoon_win)
                end, { buffer = buf_id, silent = true, nowait = true, desc = "mini.files: Harpoon 패널로 이동" })
            end,
        })

        -- 탐색기 열릴 때 Harpoon 사이드 패널 동시 표시 (고정 파일이 있을 때만)
        vim.api.nvim_create_autocmd("User", {
            group = augroup,
            pattern = "MiniFilesExplorerOpen",
            callback = function()
                local state = MiniFiles.get_explorer_state()
                saved_target_win = state and state.target_window or get_base_normal_win()
                switching_to_harpoon = false
                vim.schedule(function()
                    if MiniFiles.get_explorer_state() then
                        open_harpoon_panel()
                    end
                end)
            end,
        })

        -- 탐색기 닫힐 때 Harpoon 사이드 패널 정리 (단, <Tab> 전환 중일 때는 유지)
        vim.api.nvim_create_autocmd("User", {
            group = augroup,
            pattern = "MiniFilesExplorerClose",
            callback = function()
                if switching_to_harpoon then
                    switching_to_harpoon = false
                    return
                end
                close_harpoon_panel()
            end,
        })
    end,
    keys = {
        { "<leader>e", toggle_mini_files },
    },
}
