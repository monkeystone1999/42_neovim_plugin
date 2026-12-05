-- ==========================================================================
-- Neovim 내장 PDF 뷰어 (ImageMagick 없이 pdftoppm + snacks.image 기반)
--   - Kitty 등 그래픽 지원 터미널: pdftoppm 으로 PNG 변환 후 Neovim 창 안에 렌더링
--   - 미지원 터미널 / 't' 토글 시: pdftotext 로 텍스트 버퍼 표시 (검색/복사 가능)
-- ==========================================================================
local M = {}

local DEFAULT_DPI = 150
local MIN_DPI = 75
local MAX_DPI = 300
local DPI_STEP = 25

local active_temp_dirs = {}

local function escape_statusline(text)
    return (text or ""):gsub("%%", "%%%%")
end

local function cleanup_dir(dir)
    if not dir or dir == "" then
        return
    end
    pcall(vim.fn.delete, dir, "rf")
    active_temp_dirs[dir] = nil
end

local function can_render_image()
    if vim.fn.executable("pdftoppm") ~= 1 then
        return false, "pdftoppm 명령어를 찾을 수 없습니다."
    end
    local ok, Snacks = pcall(require, "snacks")
    if not (ok and Snacks and Snacks.image) then
        return false, "snacks.nvim 이 로드되지 않았습니다."
    end
    if type(Snacks.image.supports_terminal) == "function" then
        if not Snacks.image.supports_terminal() then
            return false, "현재 터미널은 그래픽 프로토콜을 지원하지 않습니다."
        end
    end
    return true, nil
end

local function get_total_pages(pdf_path)
    if vim.fn.executable("pdfinfo") ~= 1 then
        return nil
    end
    local res = vim.system({ "pdfinfo", pdf_path }, { text = true }):wait()
    if res.code ~= 0 or not res.stdout then
        return nil
    end
    local pages = res.stdout:match("Pages:%s*(%d+)")
    return pages and tonumber(pages) or nil
end

local function save_win_opts(state, win)
    if state.saved_win_opts or not vim.api.nvim_win_is_valid(win) then
        return
    end
    state.saved_win_opts = {
        win = win,
        number = vim.wo[win].number,
        relativenumber = vim.wo[win].relativenumber,
        signcolumn = vim.wo[win].signcolumn,
        cursorline = vim.wo[win].cursorline,
        wrap = vim.wo[win].wrap,
        winbar = vim.wo[win].winbar,
    }
end

local function restore_win_opts(state, win)
    local saved = state.saved_win_opts
    if not saved or not vim.api.nvim_win_is_valid(win) or saved.win ~= win then
        return
    end
    vim.wo[win].number = saved.number
    vim.wo[win].relativenumber = saved.relativenumber
    vim.wo[win].signcolumn = saved.signcolumn
    vim.wo[win].cursorline = saved.cursorline
    vim.wo[win].wrap = saved.wrap
    vim.wo[win].winbar = saved.winbar
    state.saved_win_opts = nil
end

local function build_winbar(state, loading)
    local fname = escape_statusline(vim.fn.fnamemodify(state.pdf_path, ":t"))
    local total = state.total_pages and tostring(state.total_pages) or "?"
    local mode_label = state.mode == "image"
        and string.format("IMG %d DPI", state.dpi)
        or "TEXT"
    local status = loading and " [Rendering...]" or ""
    local hints = state.mode == "image"
        and "[j/k] Page  [gp] Goto  [+/-] DPI  [t] Text  [o] Evince  [q] Close"
        or "[</>] Page  [gp] Goto  [t] Image  [o] Evince  [q] Close"
    return string.format("  󰈦 %s  │  %d/%s  │  %s%s  %%=%s ", fname, state.page, total, mode_label, status, hints)
end

local render_current

local function close_viewer(state, win)
    local cur_buf = state.buf
    state.closing = true

    if vim.api.nvim_win_is_valid(win) then
        if #vim.api.nvim_tabpage_list_wins(0) > 1 then
            pcall(vim.api.nvim_win_close, win, true)
        else
            restore_win_opts(state, win)
            local alt = vim.fn.bufnr("#")
            if alt > 0 and alt ~= cur_buf and vim.api.nvim_buf_is_valid(alt) and vim.bo[alt].buflisted then
                pcall(vim.api.nvim_win_set_buf, win, alt)
            else
                local empty = vim.api.nvim_create_buf(true, false)
                pcall(vim.api.nvim_win_set_buf, win, empty)
            end
        end
    end

    if cur_buf and vim.api.nvim_buf_is_valid(cur_buf) then
        pcall(vim.api.nvim_buf_delete, cur_buf, { force = true })
    end
    cleanup_dir(state.tmp_dir)
end

local function goto_page(state, win, target_page)
    local page = math.max(1, target_page)
    if state.total_pages then
        page = math.min(state.total_pages, page)
    end
    if page == state.page then
        return
    end
    state.page = page
    render_current(state, win)
end

local function bind_keymaps(buf, state, win)
    local function map(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, {
            buffer = buf,
            silent = true,
            nowait = true,
            desc = "PDF: " .. desc,
        })
    end

    local next_page = function()
        goto_page(state, win, state.page + 1)
    end
    local prev_page = function()
        goto_page(state, win, state.page - 1)
    end

    -- 공통 페이지 이동
    map("]p", next_page, "다음 페이지")
    map("[p", prev_page, "이전 페이지")
    map("<Right>", next_page, "다음 페이지")
    map("<Left>", prev_page, "이전 페이지")
    map("<PageDown>", next_page, "다음 페이지")
    map("<PageUp>", prev_page, "이전 페이지")

    -- 이미지 모드에서는 한 손 탐색용 단일 키 바인딩 추가 (텍스트 모드에서는 일반 줄 이동 유지)
    if state.mode == "image" then
        map("j", next_page, "다음 페이지")
        map("l", next_page, "다음 페이지")
        map("<Space>", next_page, "다음 페이지")
        map("k", prev_page, "이전 페이지")
        map("h", prev_page, "이전 페이지")
        map("<BS>", prev_page, "이전 페이지")
        map("gg", function()
            goto_page(state, win, 1)
        end, "첫 페이지")
        map("G", function()
            if state.total_pages then
                goto_page(state, win, state.total_pages)
            end
        end, "마지막 페이지")
    end

    -- 특정 페이지 점프
    map("gp", function()
        local total_label = state.total_pages and ("1-" .. state.total_pages) or "1+"
        vim.ui.input({ prompt = string.format("Go to page (%s): ", total_label) }, function(input)
            if not input or input == "" then
                return
            end
            local num = tonumber(input)
            if num then
                goto_page(state, win, math.floor(num))
            end
        end)
    end, "페이지 번호로 이동")

    -- DPI 조절 (이미지 모드)
    map("+", function()
        if state.mode ~= "image" then
            return
        end
        local next_dpi = math.min(MAX_DPI, state.dpi + DPI_STEP)
        if next_dpi ~= state.dpi then
            state.dpi = next_dpi
            render_current(state, win)
        end
    end, "해상도(DPI) 높이기")

    map("=", function()
        if state.mode ~= "image" then
            return
        end
        local next_dpi = math.min(MAX_DPI, state.dpi + DPI_STEP)
        if next_dpi ~= state.dpi then
            state.dpi = next_dpi
            render_current(state, win)
        end
    end, "해상도(DPI) 높이기")

    map("-", function()
        if state.mode ~= "image" then
            return
        end
        local next_dpi = math.max(MIN_DPI, state.dpi - DPI_STEP)
        if next_dpi ~= state.dpi then
            state.dpi = next_dpi
            render_current(state, win)
        end
    end, "해상도(DPI) 낮추기")

    -- 이미지 <-> 텍스트 모드 토글
    map("t", function()
        if state.mode == "image" then
            if vim.fn.executable("pdftotext") ~= 1 then
                vim.notify("pdftotext 명령어를 찾을 수 없습니다.", vim.log.levels.WARN, { title = "PDF Viewer" })
                return
            end
            state.mode = "text"
            render_current(state, win)
        else
            local ok, reason = can_render_image()
            if not ok then
                vim.notify(reason or "이미지 모드를 사용할 수 없습니다.", vim.log.levels.WARN, { title = "PDF Viewer" })
                return
            end
            state.mode = "image"
            render_current(state, win)
        end
    end, "이미지/텍스트 모드 전환")

    -- 현재 페이지 강제 다시 그리기
    map("r", function()
        local png_path = string.format("%s/p%d_r%d.png", state.tmp_dir, state.page, state.dpi)
        pcall(vim.fn.delete, png_path)
        render_current(state, win)
    end, "현재 페이지 다시 렌더링")

    -- 외부 뷰어(Evince)로 열기
    map("o", function()
        local opener = vim.fn.executable("evince") == 1 and "evince" or "xdg-open"
        if vim.fn.executable(opener) ~= 1 then
            vim.notify("외부 PDF 뷰어(evince/xdg-open)를 찾을 수 없습니다.", vim.log.levels.WARN, { title = "PDF Viewer" })
            return
        end
        vim.fn.jobstart({ opener, state.pdf_path }, { detach = true })
    end, "외부 뷰어(Evince)로 열기")

    -- 닫기
    map("q", function()
        close_viewer(state, win)
    end, "PDF 뷰어 닫기")
end

local function create_viewer_buf(state)
    local buf = vim.api.nvim_create_buf(true, true)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.b[buf].pdfviewer = true
    vim.b[buf].pdfviewer_state = state

    local fname = vim.fn.fnamemodify(state.pdf_path, ":t")
    local total = state.total_pages and tostring(state.total_pages) or "?"
    local buf_name = string.format("pdf://%s [%d/%s] #%d", fname, state.page, total, buf)
    pcall(vim.api.nvim_buf_set_name, buf, buf_name)

    return buf
end

local function swap_buffer(state, win, new_buf, on_attached)
    if not vim.api.nvim_win_is_valid(win) or not vim.api.nvim_buf_is_valid(new_buf) then
        if vim.api.nvim_buf_is_valid(new_buf) then
            pcall(vim.api.nvim_buf_delete, new_buf, { force = true })
        end
        return
    end

    local old_buf = state.buf
    state.buf = new_buf
    state.switching = true

    vim.api.nvim_win_set_buf(win, new_buf)

    if on_attached then
        on_attached(new_buf)
    end

    -- 창 표시 옵션 설정
    if state.mode == "image" then
        vim.wo[win].number = false
        vim.wo[win].relativenumber = false
        vim.wo[win].signcolumn = "no"
        vim.wo[win].cursorline = false
        vim.wo[win].wrap = false
    else
        vim.wo[win].number = true
        vim.wo[win].relativenumber = false
        vim.wo[win].signcolumn = "no"
        vim.wo[win].cursorline = true
        vim.wo[win].wrap = true
    end
    vim.wo[win].winbar = build_winbar(state, false)

    bind_keymaps(new_buf, state, win)
    state.switching = false

    -- 사용자가 :q / :bd 등으로 창을 직접 닫아도 /tmp 캐시 정리
    vim.api.nvim_create_autocmd("BufWipeout", {
        buffer = new_buf,
        once = true,
        callback = function()
            if not state.switching and state.buf == new_buf then
                cleanup_dir(state.tmp_dir)
            end
        end,
    })

    -- 이전 페이지 버퍼 정리 (snacks.image 의 기존 Kitty 이미지 placement 자동 해제)
    if old_buf and old_buf ~= new_buf and vim.api.nvim_buf_is_valid(old_buf) then
        pcall(vim.api.nvim_buf_delete, old_buf, { force = true })
    end
end

local function render_text_page(state, win, seq)
    if vim.fn.executable("pdftotext") ~= 1 then
        vim.notify("pdftotext 명령어를 찾을 수 없습니다.", vim.log.levels.ERROR, { title = "PDF Viewer" })
        return
    end

    vim.system(
        {
            "pdftotext",
            "-layout",
            "-f",
            tostring(state.page),
            "-l",
            tostring(state.page),
            state.pdf_path,
            "-",
        },
        { text = true },
        vim.schedule_wrap(function(res)
            if state.closing or state.render_seq ~= seq or not vim.api.nvim_win_is_valid(win) then
                return
            end
            if res.code ~= 0 then
                vim.notify(
                    "텍스트 추출 실패: " .. tostring(res.stderr or ""),
                    vim.log.levels.ERROR,
                    { title = "PDF Viewer" }
                )
                return
            end

            local lines = vim.split(res.stdout or "", "\n", { plain = true })
            if #lines == 0 or (#lines == 1 and lines[1] == "") then
                lines = { "(이 페이지에 추출 가능한 텍스트가 없습니다. 이미지 전용 페이지일 수 있습니다.)" }
            end

            local new_buf = create_viewer_buf(state)
            vim.bo[new_buf].modifiable = true
            vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, lines)
            vim.bo[new_buf].modifiable = false
            vim.bo[new_buf].filetype = "pdfviewer_text"

            swap_buffer(state, win, new_buf)
        end)
    )
end

local function render_image_page(state, win, seq)
    local prefix = string.format("%s/p%d_r%d", state.tmp_dir, state.page, state.dpi)
    local png_path = prefix .. ".png"

    local function show_png()
        if state.closing or state.render_seq ~= seq or not vim.api.nvim_win_is_valid(win) then
            return
        end
        local ok, Snacks = pcall(require, "snacks")
        if not (ok and Snacks and Snacks.image and Snacks.image.buf) then
            vim.notify("snacks.image 를 불러올 수 없어 텍스트 모드로 전환합니다.", vim.log.levels.WARN, { title = "PDF Viewer" })
            state.mode = "text"
            render_text_page(state, win, seq)
            return
        end

        local new_buf = create_viewer_buf(state)
        swap_buffer(state, win, new_buf, function(buf)
            Snacks.image.buf.attach(buf, { src = png_path })
        end)
    end

    if vim.fn.filereadable(png_path) == 1 then
        show_png()
        return
    end

    if vim.api.nvim_win_is_valid(win) then
        vim.wo[win].winbar = build_winbar(state, true)
    end

    vim.system(
        {
            "pdftoppm",
            "-png",
            "-singlefile",
            "-r",
            tostring(state.dpi),
            "-f",
            tostring(state.page),
            "-l",
            tostring(state.page),
            state.pdf_path,
            prefix,
        },
        { text = true },
        vim.schedule_wrap(function(res)
            if state.closing or state.render_seq ~= seq then
                return
            end
            if res.code ~= 0 or vim.fn.filereadable(png_path) ~= 1 then
                vim.notify(
                    "PDF 렌더링 실패 (page " .. state.page .. "): " .. tostring(res.stderr or ""),
                    vim.log.levels.ERROR,
                    { title = "PDF Viewer" }
                )
                return
            end
            show_png()
        end)
    )
end

render_current = function(state, win)
    state.render_seq = (state.render_seq or 0) + 1
    local seq = state.render_seq

    if state.mode == "image" then
        render_image_page(state, win, seq)
    else
        render_text_page(state, win, seq)
    end
end

function M.open(pdf_path, opts)
    opts = opts or {}
    local abs_path = vim.fn.fnamemodify(pdf_path, ":p")
    if vim.fn.filereadable(abs_path) ~= 1 then
        vim.notify("PDF 파일을 읽을 수 없습니다: " .. abs_path, vim.log.levels.ERROR, { title = "PDF Viewer" })
        return
    end

    local win = opts.win
    if not (win and vim.api.nvim_win_is_valid(win)) then
        win = vim.api.nvim_get_current_win()
    end

    local tmp_dir = vim.fn.tempname() .. "_nvim_pdf"
    vim.fn.mkdir(tmp_dir, "p")
    active_temp_dirs[tmp_dir] = true

    local img_ok, img_reason = can_render_image()
    local initial_mode = img_ok and "image" or "text"
    if not img_ok and img_reason then
        vim.notify(img_reason .. " 텍스트 모드로 엽니다.", vim.log.levels.INFO, { title = "PDF Viewer" })
    end

    local state = {
        pdf_path = abs_path,
        page = opts.page or 1,
        total_pages = get_total_pages(abs_path),
        dpi = opts.dpi or DEFAULT_DPI,
        mode = initial_mode,
        tmp_dir = tmp_dir,
        buf = opts.replace_buf,
        render_seq = 0,
        closing = false,
        switching = false,
    }

    save_win_opts(state, win)
    render_current(state, win)
end

function M.setup()
    local group = vim.api.nvim_create_augroup("UserPdfViewer", { clear = true })

    -- *.pdf 파일을 열 때 바이너리 대신 내장 PDF 뷰어로 가로채기
    vim.api.nvim_create_autocmd("BufReadCmd", {
        group = group,
        pattern = { "*.pdf", "*.PDF" },
        callback = function(ev)
            local orig_buf = ev.buf
            local pdf_path = vim.api.nvim_buf_get_name(orig_buf)
            vim.bo[orig_buf].buftype = "nofile"
            vim.bo[orig_buf].bufhidden = "wipe"
            vim.bo[orig_buf].swapfile = false
            vim.bo[orig_buf].modifiable = false

            vim.schedule(function()
                local win = vim.fn.bufwinid(orig_buf)
                if win == -1 then
                    win = vim.api.nvim_get_current_win()
                end
                M.open(pdf_path, {
                    win = win,
                    replace_buf = orig_buf,
                })
            end)
        end,
    })

    -- PDF 뷰어 창에서 다른 일반 버퍼로 전환할 때 창 옵션 복원
    vim.api.nvim_create_autocmd("BufWinEnter", {
        group = group,
        callback = function(ev)
            if vim.b[ev.buf].pdfviewer then
                return
            end
            local win = vim.api.nvim_get_current_win()
            if vim.wo[win].winbar and vim.wo[win].winbar:find("󰈦 ", 1, true) then
                vim.wo[win].winbar = ""
                vim.wo[win].number = true
                vim.wo[win].relativenumber = true
                vim.wo[win].signcolumn = "yes"
                vim.wo[win].cursorline = true
                if package.loaded["winbuf"] then
                    vim.schedule(function()
                        require("winbuf").refresh()
                    end)
                end
            end
        end,
    })

    -- Neovim 종료 시 /tmp 임시 렌더링 캐시 일괄 정리
    vim.api.nvim_create_autocmd("VimLeavePre", {
        group = group,
        callback = function()
            for dir in pairs(active_temp_dirs) do
                cleanup_dir(dir)
            end
        end,
    })

    -- 수동 실행 명령어 (:PdfOpen <파일> — 우측 분할로 열기)
    vim.api.nvim_create_user_command("PdfOpen", function(cmd_opts)
        local target = cmd_opts.args
        if target == "" then
            vim.notify("사용법: :PdfOpen <파일경로.pdf>", vim.log.levels.INFO, { title = "PDF Viewer" })
            return
        end
        vim.cmd("vsplit")
        M.open(target, { win = vim.api.nvim_get_current_win() })
    end, {
        nargs = "?",
        complete = "file",
        desc = "Open PDF inside a Neovim split window",
    })
end

return M
