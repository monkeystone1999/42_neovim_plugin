local M = {}
local mode = require("custom.mode")

-- 0) 현재 Neovim 모드 표시 컴포넌트 (42 / 42:DBG / CPP / CPP:DBG)
local function mode_component()
    return mode.statusline()
end

local function mode_color()
    local def = mode.meta()
    return { fg = def.color, gui = "bold" }
end

-- 1) 현재 활성 Workspace 이름 및 tcd 경로 표시 컴포넌트
local function workspace_component()
    local cwd = vim.fs.normalize(vim.fn.getcwd(0))
    local cwd_name = vim.fn.fnamemodify(cwd, ":t")
    if cwd_name == "" then
        cwd_name = cwd
    end

    local ok, ws = pcall(require, "custom.bases.workspace")
    if ok and ws.current_workspace and ws.current_workspace ~= "" then
        local ws_path = ws.get_path and ws.get_path(ws.current_workspace) or nil
        if ws_path and ws_path ~= cwd then
            return string.format("󰉋 WS: %s → %s", ws.current_workspace, cwd_name)
        end
        return "󰉋 WS: " .. ws.current_workspace
    end
    return "󰉋 " .. (cwd_name ~= "" and cwd_name or "root")
end

-- 2) cpp_debug 모드: CMake 프로젝트일 때 현재 빌드 타입/프리셋 및 선택된 타겟 표시
-- (package.loaded만 조회하므로 비 C/C++ 프로젝트에서 cmake-tools를 불필요하게 로드하지 않음)
local function cmake_component()
    if not mode.is("cpp_debug") then
        return ""
    end
    local cmake = package.loaded["cmake-tools"]
    if not cmake or not cmake.is_cmake_project() then
        return ""
    end

    local mode_label
    if cmake.has_cmake_preset() then
        mode_label = cmake.get_configure_preset() or "Preset"
    else
        mode_label = cmake.get_build_type() or "NoType"
    end

    local b_target = cmake.get_build_target()
    if type(b_target) == "table" then
        b_target = b_target[1]
    end
    b_target = b_target or "all"

    local l_target = cmake.get_launch_target()
    if l_target and l_target ~= "" then
        return string.format("󰔷 %s [%s ▶ %s]", mode_label, b_target, l_target)
    end
    return string.format("󰔷 %s [%s]", mode_label, b_target)
end

-- 3) 매크로 녹화 상태 & 저장된 슬롯 표시 컴포넌트 (nvim-recorder 연동, cmdheight = 0 환경에서 필수)
local function macro_recording()
    if package.loaded["recorder"] then
        local ok, status = pcall(require("recorder").recordingStatus)
        if ok and status and status ~= "" then
            return status
        end
    end
    local reg = vim.fn.reg_recording()
    if reg == "" then
        return ""
    end
    return "󰑋 Rec @" .. reg
end

local function macro_slots()
    if not package.loaded["recorder"] then
        return ""
    end
    local ok, slots = pcall(require("recorder").displaySlots)
    return (ok and slots) or ""
end

-- 4) 자동 포맷 비활성화 상태 표시 (켜져 있을 때는 깔끔하게 숨김)
local function autoformat_indicator()
    if vim.g.disable_autoformat or vim.b.disable_autoformat then
        return "󰉼 Fmt:OFF"
    end
    return ""
end

-- 5) 현재 버퍼에 연결된 활성 LSP 서버 및 린터(42 모드 Norminette) 표시 컴포넌트
local function lsp_and_linters()
    local names = {}
    local clients = vim.lsp.get_clients({ bufnr = 0 })
    if clients then
        for _, client in ipairs(clients) do
            table.insert(names, client.name)
        end
    end

    if mode.is_42() and vim.bo.filetype == "c" then
        local ok, norm = pcall(require, "custom.norminette")
        if ok and norm.is_enabled() then
            table.insert(names, "norminette")
        end
    end

    if #names == 0 then
        return "󰅚 No LSP"
    end
    return "󰒋 " .. table.concat(names, ", ")
end

function M.get_opts()
    return {
        options = {
            theme = "horizon",
            globalstatus = true,
            disabled_filetypes = {
                statusline = {},
            },
        },
        sections = {
            lualine_a = { "mode" },
            lualine_b = {
                { mode_component, color = mode_color },
                "branch",
                "diff",
                "diagnostics",
            },
            lualine_c = {
                { workspace_component, color = { gui = "bold" } },
                { cmake_component, color = { fg = "#4EC9B0" } },
                { macro_recording, color = { fg = "#ff9e64", gui = "bold" } },
                { macro_slots, color = { fg = "#7aa2f7" } },
                { autoformat_indicator, color = { fg = "#CCA700" } },
                "searchcount",
            },
            lualine_x = {
                { lsp_and_linters },
                "filesize",
                "encoding",
                "fileformat",
                "filetype",
            },
            lualine_y = { "progress" },
            lualine_z = { "location" },
        },
        inactive_sections = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = { workspace_component },
            lualine_x = { "location" },
            lualine_y = {},
            lualine_z = {},
        },
    }
end

function M.setup()
    local ok, lualine = pcall(require, "lualine")
    if ok then
        lualine.setup(M.get_opts())
    end

    -- 매크로 녹화 및 작업 디렉터리(tcd/cd) 변경 시 상태바 즉시 갱신
    vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave", "DirChanged" }, {
        callback = function()
            local loaded, ll = pcall(require, "lualine")
            if loaded then
                ll.refresh()
            end
        end,
    })
end

return M
