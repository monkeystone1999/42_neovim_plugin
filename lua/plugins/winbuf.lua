local function is_pdfviewer_buf(buf)
    return vim.api.nvim_buf_is_valid(buf)
        and (vim.b[buf].pdfviewer == true or vim.bo[buf].filetype == "pdfviewer_text")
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
                require("winbuf").move_buf("h")
            end,
            desc = "Winbuf: 버퍼를 왼쪽 창으로 이동",
        },
        {
            "<A-j>",
            function()
                require("winbuf").move_buf("j")
            end,
            desc = "Winbuf: 버퍼를 아래 창으로 이동",
        },
        {
            "<A-k>",
            function()
                require("winbuf").move_buf("k")
            end,
            desc = "Winbuf: 버퍼를 위쪽 창으로 이동",
        },
        {
            "<A-l>",
            function()
                require("winbuf").move_buf("l")
            end,
            desc = "Winbuf: 버퍼를 오른쪽 창으로 이동",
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
