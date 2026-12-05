local M = {}

local workspace = require("custom.bases.workspace")
local buffer = nil
local list_view = {}

local callbacks = {
    close = function() end,
}

local panel = {
    title = "Workspaces",
    content = {},
}

function M.set_callbacks(cbs)
    callbacks = vim.tbl_extend("force", callbacks, cbs or {})
end

function M.get_content()
    list_view = {}
    local ws_list = workspace.get_list()
    if #ws_list == 0 then
        panel.content = { " (등록된 Workspace가 없습니다. 's' 저장 / 'a' 추가)" }
    else
        local lines = {}
        for _, item in ipairs(ws_list) do
            table.insert(list_view, item.name)
            local is_active = workspace.is_cwd(item.path) and " *(active)*" or ""
            table.insert(lines, string.format(" • %-15s : %s%s", item.name, item.path, is_active))
        end
        panel.content = lines
    end
    return panel.content
end

local function get_title()
    local cwd = vim.fn.fnamemodify(vim.fn.getcwd(0), ":~")
    return " Workspaces (" .. cwd .. ") "
end

function M.refresh()
    if not buffer or not vim.api.nvim_buf_is_valid(buffer) then
        return
    end
    vim.bo[buffer].modifiable = true
    vim.api.nvim_buf_set_lines(buffer, 0, -1, false, M.get_content())
    vim.bo[buffer].modifiable = false
    for _, w in ipairs(vim.fn.win_findbuf(buffer)) do
        if vim.api.nvim_win_is_valid(w) then
            pcall(vim.api.nvim_win_set_config, w, {
                title = get_title(),
                title_pos = "center",
            })
        end
    end
end

local function bind_keymaps()
    local opts = { buffer = buffer, silent = true, nowait = true }

    -- Enter(<CR>): 커서가 위치한 워크스페이스 선택 및 로드
    vim.keymap.set("n", "<CR>", function()
        local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
        local key = list_view[cursor_row]
        if key then
            callbacks.close()
            workspace.save_load(key)
        end
    end, opts)

    -- a: 새 워크스페이스 경로 및 이름 등록
    vim.keymap.set("n", "a", function()
        local default_path = vim.fn.getcwd(0)
        vim.ui.input({ prompt = "Workspace Path : ", default = default_path, completion = "dir" }, function(cwd)
            if not cwd or cwd == "" then return end
            vim.ui.input({ prompt = "Workspace Name : " }, function(ws_name)
                if not ws_name or ws_name == "" then return end
                workspace.add(ws_name, cwd)
                M.refresh()
            end)
        end)
    end, opts)

    -- c: 현재 탭의 작업 디렉터리(tcd) 변경 (<Tab> 디렉터리 자동완성 지원)
    vim.keymap.set("n", "c", function()
        local default_path = vim.fn.getcwd(0)
        vim.ui.input({ prompt = "Change tcd Path : ", default = default_path, completion = "dir" }, function(new_path)
            if not new_path or new_path == "" then return end
            if workspace.set_tcd(new_path) then
                M.refresh()
            end
        end)
    end, opts)

    -- C (Shift+c): 커서가 위치한 워크스페이스의 등록 경로(Location) 변경 및 tcd 전환
    vim.keymap.set("n", "C", function()
        local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
        local key = list_view[cursor_row]
        if not key then return end

        local current_path = vim.fn.getcwd(0)
        for _, item in ipairs(workspace.get_list()) do
            if item.name == key then
                current_path = item.path
                break
            end
        end

        vim.ui.input({ prompt = "Relocate '" .. key .. "' Path : ", default = current_path, completion = "dir" }, function(new_path)
            if not new_path or new_path == "" then return end
            if workspace.relocate(key, new_path) then
                M.refresh()
            end
        end)
    end, opts)

    -- s: 현재 작업 디렉터리 상태를 스냅샷으로 저장
    vim.keymap.set("n", "s", function()
        local default_name = vim.fn.fnamemodify(vim.fn.getcwd(0), ":t")
        vim.ui.input({ prompt = "Snapshot Name : ", default = default_name }, function(ws_name)
            if not ws_name or ws_name == "" then return end
            workspace.save_current(ws_name)
            M.refresh()
        end)
    end, opts)

    -- d: 커서가 위치한 워크스페이스 삭제
    vim.keymap.set("n", "d", function()
        local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
        local key = list_view[cursor_row]
        if key and vim.fn.confirm(string.format("Delete workspace '%s' and its session?", key), "&Yes\n&No", 2) == 1 then
            workspace.delete(key)
            M.refresh()
        end
    end, opts)

    -- r: 커서가 위치한 워크스페이스 이름 변경
    vim.keymap.set("n", "r", function()
        local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
        local old_name = list_view[cursor_row]
        if old_name then
            vim.ui.input({ prompt = "Rename '" .. old_name .. "' to: ", default = old_name }, function(new_name)
                if not new_name or new_name == "" or new_name == old_name then return end
                workspace.rename(old_name, new_name)
                M.refresh()
            end)
        end
    end, opts)
end

function M.setup()
    buffer = vim.api.nvim_create_buf(false, true)
    vim.bo[buffer].buftype = "nofile"
    bind_keymaps()
end

function M.get_panel(row, col, width, height)
    M.refresh()
    local win_config = {
        relative = "editor",
        row = row,
        col = col,
        width = width,
        height = height,
        style = "minimal",
        border = "rounded",
        title = get_title(),
        title_pos = "center",
        footer = " s:Save, a:Add, c:tcd, C:Relocate, d:Delete, r:Rename, Enter:Select ",
        footer_pos = "center",
    }
    return { win_config, buffer }
end

return M
