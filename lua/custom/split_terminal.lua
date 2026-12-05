local M = {}

local function build_cd_cmd(target_dir)
    local shell = (vim.o.shell or ""):lower()
    if shell:find("pwsh") or shell:find("powershell") then
        return string.format("Set-Location -LiteralPath '%s'; Clear-Host\r\n", target_dir:gsub("'", "''"))
    elseif shell:find("cmd") then
        return string.format('cd /d "%s" && cls\r\n', target_dir)
    end
    return string.format("cd %s && clear\n", vim.fn.shellescape(target_dir))
end

local function spawn_terminal_in_split(split_cmd)
    local target_dir = vim.fs.normalize(vim.fn.getcwd(0))

    vim.cmd(split_cmd)
    local win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(win, buf)

    vim.wo[win].number = false
    vim.wo[win].relativenumber = false
    vim.wo[win].signcolumn = "no"

    local job_id = vim.fn.jobstart({ vim.o.shell }, {
        term = true,
        cwd = target_dir,
        env = { PWD = target_dir },
    })

    local cd_cmd = build_cd_cmd(target_dir)
    vim.defer_fn(function()
        if job_id and job_id > 0 and vim.fn.jobwait({ job_id }, 0)[1] == -1 then
            pcall(vim.fn.chansend, job_id, cd_cmd)
        end
    end, 80)

    vim.cmd("startinsert")
end

function M.open_vertical()
    spawn_terminal_in_split("vsplit")
end

function M.open_horizontal()
    spawn_terminal_in_split("split")
end

function M.setup()
    vim.keymap.set("n", "<leader>wtv", M.open_vertical, {
        silent = true,
        desc = "Vertical Split Terminal",
    })
    vim.keymap.set("n", "<leader>wts", M.open_horizontal, {
        silent = true,
        desc = "Horizontal Split Terminal",
    })
end

return M
