return {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    opts = {
        headerMaxWidth = 80,
    },
    keys = {
        {
            "<leader>sr",
            function()
                require("grug-far").open()
            end,
            mode = "n",
            desc = "Search & Replace (프로젝트 전역)",
        },
        {
            "<leader>sr",
            function()
                require("grug-far").with_visual_selection()
            end,
            mode = "v",
            desc = "Search & Replace (선택 영역)",
        },
        {
            "<leader>sw",
            function()
                require("grug-far").open({
                    prefills = { search = vim.fn.expand("<cword>") },
                })
            end,
            mode = "n",
            desc = "Search & Replace (현재 단어)",
        },
        {
            "<leader>sf",
            function()
                require("grug-far").open({
                    prefills = { paths = vim.fn.expand("%") },
                })
            end,
            mode = "n",
            desc = "Search & Replace (현재 파일)",
        },
    },
}
