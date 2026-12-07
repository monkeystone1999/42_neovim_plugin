-- Diogo-ss/42-header.nvim : 42 표준 헤더 자동 생성(<F1> / <leader>cH / :Stdheader) 및 저장 시 Updated 자동 갱신
-- 환경변수 USER / MAIL 이 설정되어 있으면 자동 사용되며, 없으면 기본값을 사용합니다.
return {
    "Diogo-ss/42-header.nvim",
    ft = { "c", "make" },
    cmd = { "Stdheader" },
    keys = {
        { "<F1>", "<cmd>Stdheader<cr>", desc = "42 Header: 표준 헤더 삽입/갱신" },
        { "<leader>cH", "<cmd>Stdheader<cr>", desc = "42 Header: 표준 헤더 삽입/갱신" },
    },
    opts = function()
        local user = vim.g.ft42_user or vim.env.USER or "suoh"
        local mail = vim.g.ft42_mail or vim.env.MAIL or (user .. "@student.42.fr")
        return {
            default_map = true,
            auto_update = true,
            user = user,
            mail = mail,
        }
    end,
    config = function(_, opts)
        require("42header").setup(opts)
    end,
}
