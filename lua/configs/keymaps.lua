-- ==========================================================================
-- Floating Terminal (<leader>tt / <leader>tT)
-- ==========================================================================
local float_term = {
    buf = nil,
    win = nil,
    job_id = nil,
    cwd = nil,
}

local function get_float_term_config(target_dir)
    local width = math.floor(vim.o.columns * 0.8)
    local height = math.floor((vim.o.lines - vim.o.cmdheight) * 0.8)
    local row = math.floor(((vim.o.lines - vim.o.cmdheight) - height) / 2)
    local col = math.floor((vim.o.columns - width) / 2)

    local title = " Terminal "
    if target_dir and target_dir ~= "" then
        title = " Terminal (" .. vim.fn.fnamemodify(target_dir, ":~") .. ") "
    end

    return {
        relative = "editor",
        row = row,
        col = col,
        width = math.max(width, 40),
        height = math.max(height, 10),
        style = "minimal",
        border = "rounded",
        title = title,
        title_pos = "center",
        footer = " <Esc> / [n] q : Close | <C-\\><C-n> : Normal Mode ",
        footer_pos = "center",
        zindex = 60,
    }
end

local function resolve_term_dir(use_root)
    if use_root then
        return vim.fn.has("win32") == 1 and "C:/" or "/"
    end
    return vim.fs.normalize(vim.fn.getcwd(0))
end

local function build_cd_cmd(target_dir)
    local shell = (vim.o.shell or ""):lower()
    if shell:find("pwsh") or shell:find("powershell") then
        return string.format("Set-Location -LiteralPath '%s'; Clear-Host\r\n", target_dir:gsub("'", "''"))
    elseif shell:find("cmd") then
        return string.format('cd /d "%s" && cls\r\n', target_dir)
    end
    return string.format("cd %s && clear\n", vim.fn.shellescape(target_dir))
end

local function is_term_alive()
    if not float_term.buf or not vim.api.nvim_buf_is_valid(float_term.buf) then
        return false
    end
    if vim.bo[float_term.buf].buftype ~= "terminal" then
        return false
    end
    if not float_term.job_id or float_term.job_id <= 0 then
        return false
    end
    return vim.fn.jobwait({ float_term.job_id }, 0)[1] == -1
end

local function close_float_term()
    if float_term.win and vim.api.nvim_win_is_valid(float_term.win) then
        vim.api.nvim_win_close(float_term.win, true)
        float_term.win = nil
    end
end

local function bind_term_keymaps(buf)
    local opts = { buffer = buf, silent = true, nowait = true }

    -- 터미널 모드(t) 및 노멀 모드(n)에서 <Esc>를 누르면 즉시 창 닫기
    vim.keymap.set({ "t", "n" }, "<Esc>", function()
        close_float_term()
    end, opts)

    -- 노멀 모드(n)에서 q 를 누르면 즉시 창 닫기
    vim.keymap.set("n", "q", function()
        close_float_term()
    end, opts)
end

-- use_root:
--   false (<leader>tt) : 현재 Neovim pwd(vim.fn.getcwd(0))로 cd 후 플로팅 터미널 표시
--   true  (<leader>tT) : 파일시스템 루트(/)로 cd 후 플로팅 터미널 표시
local function open_float_term(use_root)
    -- 이미 창이 열려 있으면 닫기(토글)
    if float_term.win and vim.api.nvim_win_is_valid(float_term.win) then
        close_float_term()
        return
    end

    local target_dir = resolve_term_dir(use_root)
    local need_new_term = not is_term_alive()

    if need_new_term then
        if float_term.buf and vim.api.nvim_buf_is_valid(float_term.buf) then
            pcall(vim.api.nvim_buf_delete, float_term.buf, { force = true })
        end
        float_term.buf = vim.api.nvim_create_buf(false, true)
        vim.bo[float_term.buf].bufhidden = "hide"
        float_term.job_id = nil
    end

    float_term.cwd = target_dir
    float_term.win = vim.api.nvim_open_win(float_term.buf, true, get_float_term_config(float_term.cwd))

    local cd_cmd = build_cd_cmd(target_dir)
    if need_new_term then
        float_term.job_id = vim.fn.jobstart({ vim.o.shell }, {
            term = true,
            cwd = target_dir,
            env = { PWD = target_dir },
        })
        bind_term_keymaps(float_term.buf)
        local job_id = float_term.job_id
        vim.defer_fn(function()
            if job_id and job_id > 0 and vim.fn.jobwait({ job_id }, 0)[1] == -1 then
                pcall(vim.fn.chansend, job_id, cd_cmd)
            end
        end, 80)
    else
        pcall(vim.fn.chansend, float_term.job_id, cd_cmd)
    end

    vim.cmd("startinsert")
end

-- 창 크기 변경 시 열려 있는 플로팅 터미널 크기 자동 갱신
vim.api.nvim_create_autocmd("VimResized", {
    group = vim.api.nvim_create_augroup("FloatTermResize", { clear = true }),
    callback = function()
        if float_term.win and vim.api.nvim_win_is_valid(float_term.win) then
            vim.api.nvim_win_set_config(float_term.win, get_float_term_config(float_term.cwd))
        end
    end,
})

-- <leader>tT : 루트(/) 디렉터리에서 플로팅 터미널 열기
vim.keymap.set({ "n", "t" }, "<leader>tT", function()
    open_float_term(true)
end, { silent = true })

-- <leader>tt : 현재 pwd로 cd 후 플로팅 터미널 열기
vim.keymap.set({ "n", "t" }, "<leader>tt", function()
    open_float_term(false)
end, { silent = true })

-- ==========================================================================
-- 읽기 전용 / 보조 유틸리티 창에서 q 및 <Esc> 로 즉시 닫기
-- ==========================================================================
vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("CloseWithQAndEsc", { clear = true }),
    pattern = {
        "help",
        "qf",
        "ClangdAST",
        "ClangdTypeHierarchy",
        "notify",
        "lspinfo",
        "checkhealth",
        "man",
    },
    callback = function(ev)
        local opts = { buffer = ev.buf, silent = true, nowait = true }
        vim.keymap.set("n", "q", "<cmd>close<cr>", opts)
        vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", opts)
    end,
})

-- ==========================================================================
-- 창 크기 조절 (<C-Up>/<C-Down> 높이, <C-Left>/<C-Right> 너비)
-- ==========================================================================
local function has_ancestor_layout(node, target_win, target_kind, matched)
    local kind = node[1]
    if kind == "leaf" then
        if node[2] == target_win then
            return matched == true
        end
        return nil
    end
    local next_matched = matched or (kind == target_kind)
    for _, child in ipairs(node[2]) do
        local found = has_ancestor_layout(child, target_win, target_kind, next_matched)
        if found ~= nil then
            return found
        end
    end
    return nil
end

local function resize_window(axis, delta)
    local win = vim.api.nvim_get_current_win()
    -- 플로팅 창은 제외
    if vim.api.nvim_win_get_config(win).relative ~= "" then
        return
    end

    local layout = vim.fn.winlayout()
    if axis == "width" then
        -- 좌우(수직) 분할이 있을 때만 너비 조절
        if not has_ancestor_layout(layout, win, "row", false) then
            return
        end
        local step = delta * 4
        local sign = step > 0 and "+" or ""
        pcall(vim.cmd, "vertical resize " .. sign .. step)
    elseif axis == "height" then
        -- 상하(수평) 분할이 있을 때만 높이 조절 (단일 창/수직 분할만 있을 때 cmdheight 변경 방지)
        if not has_ancestor_layout(layout, win, "col", false) then
            return
        end
        local step = delta * 2
        local sign = step > 0 and "+" or ""
        pcall(vim.cmd, "resize " .. sign .. step)
    end
end

vim.keymap.set({ "n", "t" }, "<C-Up>", function()
    resize_window("height", 1)
end, { silent = true, desc = "Window: 높이 확대" })

vim.keymap.set({ "n", "t" }, "<C-Down>", function()
    resize_window("height", -1)
end, { silent = true, desc = "Window: 높이 축소" })

vim.keymap.set({ "n", "t" }, "<C-Right>", function()
    resize_window("width", 1)
end, { silent = true, desc = "Window: 너비 확대" })

vim.keymap.set({ "n", "t" }, "<C-Left>", function()
    resize_window("width", -1)
end, { silent = true, desc = "Window: 너비 축소" })

-- 분할 터미널(비-플로팅)에서 <Esc> 로 Normal 모드 전환
vim.keymap.set("t", "<Esc>", function()
    if vim.api.nvim_win_get_config(0).relative ~= "" then
        return "<Esc>"
    end
    return "<C-\\><C-n>"
end, { expr = true, silent = true, desc = "Terminal: Normal 모드 전환 (<Esc>)" })

-- 탭/공백/줄 끝 공백 시각화 토글 (<leader>tl)
vim.keymap.set("n", "<leader>tl", function()
    vim.wo.list = not vim.wo.list
    vim.notify("Whitespace list: " .. (vim.wo.list and "ON" or "OFF"), vim.log.levels.INFO, { title = "Options" })
end, { silent = true, desc = "Toggle Whitespace/Tab visibility (list)" })
