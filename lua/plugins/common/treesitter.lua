local mode = require("custom.mode")

return {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
        local ts = require("nvim-treesitter")
        ts.setup()

        local parsers = {
            "c",
            "lua",
            "vim",
            "vimdoc",
            "make",
            "bash",
            "json",
            "markdown",
            "markdown_inline",
        }

        if mode.is_42() then
            vim.list_extend(parsers, { "python" })
        else
            vim.list_extend(parsers, {
                "cpp",
                "cmake",
            })
        end

        -- 필요한 파서 자동 설치 (이미 설치되어 있으면 무시됨)
        ts.install(parsers)

        -- 파일 열릴 때 Treesitter 하이라이팅 및 들여쓰기 활성화
        vim.api.nvim_create_autocmd("FileType", {
            group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
            callback = function(ev)
                if pcall(vim.treesitter.start, ev.buf) then
                    vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
                end
            end,
        })
    end,
}
