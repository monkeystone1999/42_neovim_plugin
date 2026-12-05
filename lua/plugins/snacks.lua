return {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {
        -- ImageMagick 없이 Kitty 네이티브 PNG 렌더링만 활성화
        -- (.pdf 파일은 lua/custom/pdfviewer.lua 가 pdftoppm 으로 PNG 변환 후 전달)
        image = {
            enabled = true,
            formats = { "png" },
            doc = {
                enabled = false,
            },
        },
    },
}
