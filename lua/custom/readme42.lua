-- ==========================================================================
-- 42 Curriculum README.md 자동 템플릿 삽입
--   - 로그인 우선순위: setup({ login = ... }) -> vim.g.ft42_user -> $USER -> "marvin"
--   - 새 README.md 생성(BufNewFile) 또는 0바이트 빈 README.md 열기(BufReadPost) 시
--     42 필수 규격(# Description, # Instructions, # Resources)을 자동 삽입합니다.
--   - 팀 프로젝트에서는 :Readme42 login2 login3 명령어로 팀원을 함께 채울 수 있습니다.
-- ==========================================================================
local M = {}

local default_config = {
    login = nil, -- nil 이면 vim.g.ft42_user -> vim.env.USER -> "marvin" 순으로 자동 해석
    pattern = "README.md",
    heading = "#",
    sections = {
        {
            title = "Description",
            hint = "<!-- Project goal and brief overview -->",
        },
        {
            title = "Instructions",
            hint = "<!-- Compilation, installation, and/or execution -->",
        },
        {
            title = "Resources",
            hint = {
                "<!-- References (documentation, articles, tutorials, etc.) -->",
                "<!-- AI Usage: specify for which tasks and which parts of the project AI was used -->",
            },
        },
    },
}

M.config = vim.deepcopy(default_config)

local function non_empty(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

local function resolve_login()
    return non_empty(M.config.login)
        or non_empty(vim.g.ft42_user)
        or non_empty(vim.env.USER)
        or "marvin"
end

local function build_lines(extra_logins)
    local logins = { resolve_login() }
    if extra_logins then
        for _, login in ipairs(extra_logins) do
            if login ~= "" and login ~= logins[1] then
                table.insert(logins, login)
            end
        end
    end

    local lines = {
        string.format(
            "*This project has been created as part of the 42 curriculum by %s.*",
            table.concat(logins, ", ")
        ),
    }

    local heading = M.config.heading or "#"
    for _, section in ipairs(M.config.sections or {}) do
        table.insert(lines, "")
        table.insert(lines, string.format("%s %s", heading, section.title))
        table.insert(lines, "")
        if type(section.hint) == "table" then
            for _, hint_line in ipairs(section.hint) do
                table.insert(lines, hint_line)
            end
        elseif type(section.hint) == "string" and section.hint ~= "" then
            table.insert(lines, section.hint)
        end
    end
    table.insert(lines, "")

    return lines
end

local function is_empty_buffer(buf)
    if not vim.api.nvim_buf_is_valid(buf) then
        return false
    end
    if vim.bo[buf].buftype ~= "" or not vim.bo[buf].modifiable then
        return false
    end
    local count = vim.api.nvim_buf_line_count(buf)
    if count > 1 then
        return false
    end
    local first = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    return first == ""
end

function M.insert(buf, extra_logins)
    buf = buf or vim.api.nvim_get_current_buf()
    local lines = build_lines(extra_logins)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local win = vim.fn.bufwinid(buf)
    if win ~= -1 and vim.api.nvim_win_is_valid(win) then
        pcall(vim.api.nvim_win_set_cursor, win, { 5, 0 })
    end
end

function M.setup(opts)
    M.config = vim.tbl_deep_extend("force", vim.deepcopy(default_config), opts or {})

    local group = vim.api.nvim_create_augroup("UserReadme42Template", { clear = true })
    local pattern = M.config.pattern

    -- 새 README.md 생성 시 자동 삽입 (:e README.md, nvim README.md 등)
    vim.api.nvim_create_autocmd("BufNewFile", {
        group = group,
        pattern = pattern,
        callback = function(ev)
            if is_empty_buffer(ev.buf) then
                M.insert(ev.buf)
            end
        end,
    })

    -- mini.files / touch 등으로 방금 만든 0바이트 빈 README.md 를 열 때도 자동 삽입
    vim.api.nvim_create_autocmd("BufReadPost", {
        group = group,
        pattern = pattern,
        callback = function(ev)
            local path = vim.api.nvim_buf_get_name(ev.buf)
            if vim.fn.getfsize(path) == 0 and is_empty_buffer(ev.buf) then
                M.insert(ev.buf)
            end
        end,
    })

    -- 수동 삽입 / 팀원 로그인 추가용 명령어 (:Readme42 [login2 login3 ...])
    vim.api.nvim_create_user_command("Readme42", function(cmd_opts)
        M.insert(0, cmd_opts.fargs)
    end, {
        nargs = "*",
        desc = "Insert 42 curriculum README.md template (optional extra teammate logins)",
    })
end

return M
