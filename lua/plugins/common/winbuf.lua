local function is_pdfviewer_buf(buf)
    return vim.api.nvim_buf_is_valid(buf)
        and (vim.b[buf].pdfviewer == true or vim.bo[buf].filetype == "pdfviewer_text")
end

local function move_or_split_buf(dir)
    if vim.api.nvim_win_get_config(0).relative ~= "" then
        return
    end
    require("winbuf").move_buf(dir)
end

local function find_buf_entry_index(tbl, cur_buf)
    if type(tbl) ~= "table" then
        return nil
    end
    local n = #tbl
    if n < 2 then
        return nil
    end
    local count = 0
    local found_idx = nil
    for k, v in pairs(tbl) do
        if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
            return nil
        end
        if type(v) == "number" then
            if v == cur_buf then
                found_idx = k
            end
        elseif type(v) == "table" and (v.bufnr == cur_buf or v.buf == cur_buf or v.id == cur_buf) then
            found_idx = k
        else
            return nil
        end
        count = count + 1
    end
    if count ~= n then
        return nil
    end
    return found_idx
end

local function apply_reorder_to_array(arr, idx, delta)
    local n = #arr
    if n < 2 or idx < 1 or idx > n then
        return false
    end
    local target = idx + delta
    if target >= 1 and target <= n then
        arr[idx], arr[target] = arr[target], arr[idx]
    elseif target < 1 then
        local item = table.remove(arr, 1)
        table.insert(arr, item)
    else
        local item = table.remove(arr, n)
        table.insert(arr, 1, item)
    end
    return true
end

-- 현재 창(winbuf)의 버퍼 탭 배열에서 현재 버퍼의 순서를 좌(-1)/우(+1)로 이동
local function reorder_winbuf(delta)
    local win = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_config(win).relative ~= "" then
        return
    end
    local cur_buf = vim.api.nvim_win_get_buf(win)
    if is_pdfviewer_buf(cur_buf) or vim.bo[cur_buf].buftype ~= "" then
        return
    end

    local wb = require("winbuf")
    if type(wb.reorder) == "function" then
        wb.reorder(delta)
        return
    end

    local mutated = {}
    local changed = false

    local function try_mutate_list(arr)
        if type(arr) ~= "table" or mutated[arr] then
            return false
        end
        local idx = find_buf_entry_index(arr, cur_buf)
        if not idx then
            return false
        end
        mutated[arr] = true
        if apply_reorder_to_array(arr, idx, delta) then
            changed = true
            return true
        end
        return false
    end

    local function try_win_container(tbl, depth)
        if type(tbl) ~= "table" or depth > 3 then
            return
        end
        local entry = rawget(tbl, win) or rawget(tbl, tostring(win))
        if type(entry) == "table" then
            if not try_mutate_list(entry) then
                for _, sub in pairs(entry) do
                    try_mutate_list(sub)
                end
            end
        end
        if depth < 3 then
            for k, v in pairs(tbl) do
                if type(v) == "table" and k ~= win and k ~= tostring(win) then
                    try_win_container(v, depth + 1)
                end
            end
        end
    end

    local seen_fns = {}
    local seen_tbls = {}
    local function inspect_fn(fn)
        if type(fn) ~= "function" or seen_fns[fn] then
            return
        end
        seen_fns[fn] = true
        local i = 1
        while true do
            local name, val = debug.getupvalue(fn, i)
            if not name then
                break
            end
            if type(val) == "table" and not seen_tbls[val] and val ~= _G then
                seen_tbls[val] = true
                try_win_container(val, 1)
                for _, fv in pairs(val) do
                    if type(fv) == "function" then
                        inspect_fn(fv)
                    end
                end
            elseif type(val) == "function" then
                inspect_fn(val)
            end
            i = i + 1
        end
    end

    for mod_name, mod in pairs(package.loaded) do
        if (mod_name == "winbuf" or vim.startswith(mod_name, "winbuf.")) and type(mod) == "table" then
            if not seen_tbls[mod] then
                seen_tbls[mod] = true
                try_win_container(mod, 1)
            end
            for _, v in pairs(mod) do
                if type(v) == "function" then
                    inspect_fn(v)
                end
            end
        end
    end

    local ok_vars, win_vars = pcall(vim.fn.getwinvar, win, "")
    if ok_vars and type(win_vars) == "table" then
        for k, v in pairs(win_vars) do
            if type(k) == "string" and (k:lower():find("winbuf") or k:lower():find("buf")) then
                if type(v) == "table" then
                    local idx = find_buf_entry_index(v, cur_buf)
                    if idx and apply_reorder_to_array(v, idx, delta) then
                        vim.w[win][k] = v
                        changed = true
                    else
                        local sub_changed = false
                        for sk, sv in pairs(v) do
                            local sidx = find_buf_entry_index(sv, cur_buf)
                            if sidx and apply_reorder_to_array(sv, sidx, delta) then
                                v[sk] = sv
                                sub_changed = true
                            end
                        end
                        if sub_changed then
                            vim.w[win][k] = v
                            changed = true
                        end
                    end
                end
            end
        end
    end

    if changed then
        local ok_r, render = pcall(require, "winbuf.render")
        if ok_r and type(render.refresh_all) == "function" then
            render.refresh_all()
        end
        vim.cmd("redrawstatus")
    end
end

return {
    "e-sigs/winbuf.nvim",
    event = "VeryLazy",
    dependencies = {
        "nvim-tree/nvim-web-devicons",
    },
    opts = {
        style = "thin",
        diagnostics = "nvim_lsp",
        show_close_icon = true,
        hide_single = false,
    },
    config = function(_, opts)
        require("winbuf").setup(opts)

        -- winbuf.render.refresh_all() 은 기본적으로 buftype ~= "" 인 모든 창의 winbar 를 "" 로 초기화하므로,
        -- 커스텀 PDF 뷰어(lua/custom/pdfviewer.lua)와 플로팅 창의 winbar 를 덮어쓰지 않도록 예외 처리
        local render = require("winbuf.render")
        local orig_eval_win = render.eval_win

        render.eval_win = function(win)
            if not vim.api.nvim_win_is_valid(win) then
                return ""
            end
            local buf = vim.api.nvim_win_get_buf(win)
            if is_pdfviewer_buf(buf) then
                return ""
            end
            return orig_eval_win(win)
        end

        render.refresh_all = function()
            for _, win in ipairs(vim.api.nvim_list_wins()) do
                if vim.api.nvim_win_is_valid(win) then
                    local cfg = vim.api.nvim_win_get_config(win)
                    if cfg.relative == "" then
                        local buf = vim.api.nvim_win_get_buf(win)
                        if is_pdfviewer_buf(buf) then
                            -- PDF 뷰어 자체 winbar(페이지/DPI/단축키 안내) 유지
                        elseif vim.bo[buf].buftype == "" then
                            vim.api.nvim_set_option_value(
                                "winbar",
                                "%{%v:lua.require'winbuf.render'.eval_win(" .. win .. ")%}",
                                { win = win }
                            )
                        else
                            vim.api.nvim_set_option_value("winbar", "", { win = win })
                        end
                    end
                end
            end
        end

        render.refresh_all()
    end,
    keys = {
        {
            "<S-h>",
            function()
                require("winbuf").cycle(-1)
            end,
            desc = "Winbuf: 현재 창 이전 버퍼",
        },
        {
            "<S-l>",
            function()
                require("winbuf").cycle(1)
            end,
            desc = "Winbuf: 현재 창 다음 버퍼",
        },
        {
            "<A-h>",
            function()
                reorder_winbuf(-1)
            end,
            desc = "Winbuf: 현재 버퍼 탭을 왼쪽으로 순서 이동",
        },
        {
            "<A-l>",
            function()
                reorder_winbuf(1)
            end,
            desc = "Winbuf: 현재 버퍼 탭을 오른쪽으로 순서 이동",
        },
        {
            "<C-w>s",
            function()
                move_or_split_buf("j")
            end,
            desc = "Winbuf: 버퍼를 아래 분할 창으로 이동/분할",
        },
        {
            "<C-w><C-s>",
            function()
                move_or_split_buf("j")
            end,
        },
        {
            "<C-w>v",
            function()
                move_or_split_buf("l")
            end,
            desc = "Winbuf: 버퍼를 오른쪽 분할 창으로 이동/분할",
        },
        {
            "<C-w><C-v>",
            function()
                move_or_split_buf("l")
            end,
        },
        {
            "<leader>bd",
            function()
                local buf = vim.api.nvim_get_current_buf()
                if is_pdfviewer_buf(buf) then
                    vim.api.nvim_feedkeys("q", "m", false)
                    return
                end
                require("winbuf").close_buf()
            end,
            desc = "Winbuf: 현재 창에서 버퍼 닫기",
        },
        {
            "<leader>bD",
            function()
                require("winbuf").close_split()
            end,
            desc = "Winbuf: 현재 분할 창 닫기 (고아 버퍼 정리)",
        },
    },
}
