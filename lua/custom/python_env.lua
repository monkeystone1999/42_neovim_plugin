-- Python 가상환경(.venv / venv / VIRTUAL_ENV / CONDA_PREFIX) 및 Ruff 설정 탐색 유틸리티
local M = {}

local function executable_python(venv_dir)
    if not venv_dir or venv_dir == "" then
        return nil
    end
    local candidates = {
        vim.fs.joinpath(venv_dir, "bin", "python"),
        vim.fs.joinpath(venv_dir, "bin", "python3"),
        vim.fs.joinpath(venv_dir, "Scripts", "python.exe"),
    }
    for _, bin in ipairs(candidates) do
        if vim.fn.executable(bin) == 1 then
            return bin
        end
    end
    return nil
end

--- 주어진 프로젝트 경로에서 사용할 Python 인터프리터 경로 자동 탐지
---@param start_dir string?
---@return string
function M.resolve_python(start_dir)
    -- 1. 활성화된 VIRTUAL_ENV / CONDA_PREFIX 우선
    local from_venv = executable_python(vim.env.VIRTUAL_ENV)
    if from_venv then
        return from_venv
    end

    local from_conda = executable_python(vim.env.CONDA_PREFIX)
    if from_conda then
        return from_conda
    end

    -- 2. 프로젝트 루트 상위로 올라가며 .venv / venv 디렉터리 탐색
    local dir = start_dir and start_dir ~= "" and start_dir or vim.fn.getcwd(0)
    local found = vim.fs.find({ ".venv", "venv" }, {
        path = dir,
        upward = true,
        type = "directory",
    })
    for _, venv_dir in ipairs(found) do
        local bin = executable_python(venv_dir)
        if bin then
            return bin
        end
    end

    -- 3. 시스템 기본 python3 폴백
    local sys_py = vim.fn.exepath("python3")
    if sys_py and sys_py ~= "" then
        return sys_py
    end
    return "python3"
end

--- 프로젝트에 별도 Ruff 설정 파일(ruff.toml / .ruff.toml / pyproject.toml)이 있는지 확인
---@param start_dir string?
---@return boolean
function M.has_ruff_config(start_dir)
    local dir = start_dir and start_dir ~= "" and start_dir or vim.fn.getcwd(0)
    local found = vim.fs.find({ "ruff.toml", ".ruff.toml", "pyproject.toml" }, {
        path = dir,
        upward = true,
        type = "file",
    })
    return #found > 0
end

return M
