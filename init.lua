if vim.g.vscode then
    return
end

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

-- Setup lazy.nvim
require("lazy").setup({
    rocks = { enabled = false },
    spec = {
        { import = "plugins" },
    },
    install = { colorscheme = { "habamax" } },
    checker = { enabled = true },
})

require("custom.workspace.workspace_buffer").setup()
require("custom.dashboard.dashboard").setup()
require("custom.split_terminal").setup()
require("custom.norminette").setup()
require("custom.runner").setup()
require("custom.pdfviewer").setup()
require("custom.readme42").setup()
