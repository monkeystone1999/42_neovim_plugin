return {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    cmd = { "RenderMarkdown" },
    dependencies = {
        "nvim-treesitter/nvim-treesitter",
        "nvim-tree/nvim-web-devicons",
    },
    keys = {
        {
            "<leader>tm",
            "<cmd>RenderMarkdown toggle<cr>",
            desc = "Toggle Markdown Render",
        },
    },
    opts = {
        completions = {
            blink = { enabled = true },
        },
        anti_conceal = {
            enabled = true, -- 커서가 있는 줄은 원본 마크다운 문법 표시
        },
        latex = {
            enabled = false, -- 외부 LaTeX 도구(pylatexenc 등) 미설치 환경 경고 방지
        },
    },
}
