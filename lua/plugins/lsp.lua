return {
    -- Mason: LSP / 포매터 바이너리 설치 및 관리
    {
        "mason-org/mason.nvim",
        opts = {
            ui = {
                icons = {
                    package_installed = "✓",
                    package_pending = "➜",
                    package_uninstalled = "✗",
                },
            },
        },
    },

    -- clangd 확장 기능 (C 전용)
    {
        "p00f/clangd_extensions.nvim",
        ft = { "c" },
        opts = {
            ast = {
                role_icons = {
                    type = "",
                    declaration = "",
                    expression = "",
                    specifier = "",
                    statement = "",
                    ["template argument"] = "",
                },
            },
        },
    },

    -- Neovim Native LSP 설정 데이터
    {
        "neovim/nvim-lspconfig",
    },

    -- Mason과 Native LSP 연결 (C: clangd, Python: ruff + basedpyright, Lua: lua_ls)
    {
        "mason-org/mason-lspconfig.nvim",
        dependencies = {
            "mason-org/mason.nvim",
            "neovim/nvim-lspconfig",
            "p00f/clangd_extensions.nvim",
            "saghen/blink.cmp",
        },
        config = function()
            -- 전역 진단(Diagnostics) 표시 설정 (LSP + Norminette 통합)
            vim.diagnostic.config({
                underline = true,
                update_in_insert = false,
                severity_sort = true,
                virtual_text = {
                    prefix = "●",
                    spacing = 2,
                    source = "if_many",
                },
                float = {
                    border = "rounded",
                    source = true,
                },
                signs = {
                    text = {
                        [vim.diagnostic.severity.ERROR] = " ",
                        [vim.diagnostic.severity.WARN] = " ",
                        [vim.diagnostic.severity.HINT] = "󰌵 ",
                        [vim.diagnostic.severity.INFO] = " ",
                    },
                },
            })

            local capabilities = require("blink.cmp").get_lsp_capabilities()

            -- 모든 LSP 서버에 Blink completion capabilities 적용
            vim.lsp.config("*", {
                capabilities = capabilities,
            })

            -- Lua Language Server
            vim.lsp.config("lua_ls", {
                settings = {
                    Lua = {
                        diagnostics = {
                            globals = { "vim" },
                        },
                        workspace = {
                            checkThirdParty = false,
                        },
                        telemetry = {
                            enable = false,
                        },
                    },
                },
            })

            -- C Language Server (42 Norm 환경 고려: 헤더 자동 삽입 비활성화, 포맷은 c_formatter_42 전담)
            vim.lsp.config("clangd", {
                filetypes = { "c" },
                cmd = {
                    "clangd",
                    "--background-index",
                    "--clang-tidy",
                    "--header-insertion=never",
                    "--completion-style=detailed",
                    "--function-arg-placeholders=1",
                },
                init_options = {
                    usePlaceholders = true,
                    completeUnimported = false,
                    clangdFileStatus = true,
                    -- compile_commands.json이 없는 42 Makefile 프로젝트용 기본 C 플래그 (.h 포함 C로 파싱)
                    fallbackFlags = {
                        "-xc",
                        "-Wall",
                        "-Wextra",
                        "-Werror",
                        "-Iinclude",
                        "-Iincludes",
                        "-Iinc",
                        "-I.",
                    },
                },
            })

            -- Python Linter / Formatter LSP (Ruff: 프로젝트별 ruff.toml이 없을 때 42 flake8 79자 기준 적용)
            vim.lsp.config("ruff", {
                init_options = {
                    settings = {
                        logLevel = "error",
                        lineLength = 79,
                        lint = {
                            extendSelect = { "E", "W", "F", "I" },
                        },
                    },
                },
            })

            -- Python Type Checker / Completion / Navigation LSP (basedpyright + .venv 자동 감지)
            local python_env = require("custom.python_env")
            vim.lsp.config("basedpyright", {
                before_init = function(_, config)
                    config.settings = config.settings or {}
                    config.settings.python = config.settings.python or {}
                    config.settings.python.pythonPath = python_env.resolve_python(config.root_dir)
                end,
                settings = {
                    basedpyright = {
                        disableOrganizeImports = true, -- import 정리는 Ruff에 위임
                        analysis = {
                            typeCheckingMode = "standard",
                            autoSearchPaths = true,
                            useLibraryCodeForTypes = true,
                        },
                    },
                },
            })

            -- 전역 진단 탐색 단축키 (Norminette 등 비-LSP 진단에도 동작)
            vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, {
                silent = true,
                desc = "Diagnostics: 현재 줄 진단 팝업",
            })
            vim.keymap.set("n", "]d", function()
                vim.diagnostic.jump({ count = 1, float = true })
            end, { silent = true, desc = "Diagnostics: 다음 진단으로 이동" })
            vim.keymap.set("n", "[d", function()
                vim.diagnostic.jump({ count = -1, float = true })
            end, { silent = true, desc = "Diagnostics: 이전 진단으로 이동" })

            -- LSP Attach 단축키 및 서버별 능력 조정
            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("UserLspConfig", {
                    clear = true,
                }),
                callback = function(ev)
                    local client = vim.lsp.get_client_by_id(ev.data.client_id)

                    -- Ruff의 hover는 비활성화하여 basedpyright의 hover와 중복 방지
                    if client and client.name == "ruff" then
                        client.server_capabilities.hoverProvider = false
                    end

                    -- C 포맷팅은 c_formatter_42 전담 (clangd LLVM 포맷 충돌 방지)
                    if client and client.name == "clangd" then
                        client.server_capabilities.documentFormattingProvider = false
                        client.server_capabilities.documentRangeFormattingProvider = false
                    end

                    local function map(mode, lhs, rhs, desc)
                        vim.keymap.set(mode, lhs, rhs, {
                            buffer = ev.buf,
                            silent = true,
                            desc = desc,
                        })
                    end

                    -- Navigation
                    map("n", "gd", vim.lsp.buf.definition, "LSP: 정의로 이동")
                    map("n", "gD", vim.lsp.buf.declaration, "LSP: 선언으로 이동")
                    map("n", "K", vim.lsp.buf.hover, "LSP: 호버 문서 보기")
                    map("n", "gr", vim.lsp.buf.references, "LSP: 참조 목록")

                    -- Refactoring
                    map("n", "<leader>rn", vim.lsp.buf.rename, "LSP: 심볼 이름 변경")
                    map("n", "<leader>ca", vim.lsp.buf.code_action, "LSP: 코드 액션")

                    -- Inlay Hints
                    map("n", "<leader>th", function()
                        local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf })
                        vim.lsp.inlay_hint.enable(not enabled, { bufnr = ev.buf })
                    end, "Toggle Inlay Hints")

                    -- clangd-specific mappings (C)
                    if client and client.name == "clangd" then
                        map("n", "<leader>ch", "<cmd>ClangdSwitchSourceHeader<cr>", "Switch Source/Header (C)")
                        map("n", "<leader>cA", "<cmd>ClangdAST<cr>", "Show AST (C)")
                        map("n", "<leader>ci", "<cmd>ClangdSymbolInfo<cr>", "Symbol Info (C)")
                        map("n", "<leader>cth", "<cmd>ClangdTypeHierarchy<cr>", "Type Hierarchy (C)")
                    end
                end,
            })

            -- Mason LSP integration
            require("mason-lspconfig").setup({
                ensure_installed = {
                    "lua_ls",
                    "clangd",
                    "ruff",
                    "basedpyright",
                },
                automatic_enable = true,
            })
        end,
    },
}
