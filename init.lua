if vim.g.vscode then
    return
end

local mode = require("custom.mode")
mode.init()

require("configs.options")
require("custom.base_setup").setup()

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
    local lazyrepo = "https://github.com/folke/lazy.nvim.git"
    local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
    if vim.v.shell_error ~= 0 then
        vim.api.nvim_echo({
            { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
            { out, "WarningMsg" },
            { "\nPress any key to exit..." },
        }, true, {})
        vim.fn.getchar()
        os.exit(1)
    end
end
vim.opt.rtp:prepend(lazypath)

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
require("configs.keymaps")

-- Setup lazy.nvim (common + active mode import + inactive mode cond=false)
require("lazy").setup({
    rocks = { enabled = false },
    spec = mode.build_lazy_spec(),
    install = { colorscheme = { "habamax" } },
    checker = { enabled = true },
})

mode.setup()

-- 공통 커스텀 모듈
require("custom.workspace.workspace_buffer").setup()
require("custom.dashboard.dashboard").setup()
require("custom.split_terminal").setup()

-- 모드별 커스텀 모듈
-- 42 영역(42 / 42_debug) 공통: Norminette (편집 중 검사 + 릴리즈 전 최종 검사)
if mode.is_42() then
    require("custom.norminette").setup()
end

if mode.is("42") then
    -- 42 Editing 전용
    require("custom.pdfviewer").setup()
    require("custom.readme42").setup()
    require("custom.runner").setup_templates()
elseif mode.is("42_debug") then
    -- 42 Debug / Build / Test / Release 전용
    require("custom.runner").setup()
end
