return {
    "sindrets/diffview.nvim",
    cmd = {
        "DiffviewOpen",
        "DiffviewClose",
        "DiffviewToggleFiles",
        "DiffviewFocusFiles",
        "DiffviewFileHistory",
    },
    dependencies = {
        "nvim-tree/nvim-web-devicons",
    },
    opts = {
        enhanced_diff_hl = true,
        view = {
            merge_tool = {
                layout = "diff3_mixed",
            },
        },
    },
    keys = {
        {
            "<leader>gdo",
            "<cmd>DiffviewOpen<cr>",
            desc = "Diffview: 변경사항 Diff 열기",
        },
        {
            "<leader>gdc",
            "<cmd>DiffviewClose<cr>",
            desc = "Diffview: 닫기",
        },
        {
            "<leader>gdf",
            "<cmd>DiffviewFileHistory %<cr>",
            desc = "Diffview: 현재 파일 커밋 히스토리",
        },
        {
            "<leader>gdh",
            "<cmd>DiffviewFileHistory<cr>",
            desc = "Diffview: 프로젝트 전체 커밋 히스토리",
        },
    },
}
