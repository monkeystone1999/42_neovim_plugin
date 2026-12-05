return {
    "mbbill/undotree",
    cmd = "UndotreeToggle",
    init = function()
        vim.g.undotree_WindowLayout = 2
        vim.g.undotree_SetFocusWhenToggle = 1
        vim.g.undotree_ShortIndicators = 1
    end,
    keys = {
        {
            "<leader>u",
            "<cmd>UndotreeToggle<cr>",
            desc = "Undotree: 실행 취소 트리 토글",
        },
    },
}
