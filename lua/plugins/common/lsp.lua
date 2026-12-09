local mode = require("custom.mode")
local is_42 = mode.is_42()
local is_debug = mode.is_debug()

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

    -- clangd 확장 기능 (42/42_debug: C 전용, cpp/cpp_debug: C/C++)
    {
        "p00f/clangd_extensions.nvim",
        ft = is_42 and { "c" } or { "c", "cpp", "objc", "objcpp" },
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

    -- Mason과 Native LSP 연결 (모드별 LSP 구성 분기)
    {
        "mason-org/mason-lspconfig.nvim",
        dependencies = {
            "mason-org/mason.nvim",
            "neovim/nvim-lspconfig",
            "p00f/clangd_extensions.nvim",
            "saghen/blink.cmp",
        },
        config = function()
            -- 전역 진단(Diagnostics) 표시 설정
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

            -- Lua Language Server (공통)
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

            local ensure_installed
            if is_42 then
                local clangd_42 = require("custom.clangd_42")
                clangd_42.setup()

                -- [42 모드] C (Norm 고려 + 저장소 오염 없는 외부 캐시 compile_commands.json 자동 연동)
                vim.lsp.config("clangd", {
                    filetypes = { "c" },
                    root_dir = function(bufnr, on_dir)
                        if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then
                            return
                        end
                        local fname = vim.api.nvim_buf_get_name(bufnr)
                        if fname == "" or fname:match("^[%w+.-]+://") then
                            return
                        end
                        local root = clangd_42.resolve_root(fname)
                        if root then
                            on_dir(root)
                        end
                    end,
                    cmd = function(dispatchers, config)
                        local argv = {
                            "clangd",
                            "--background-index",
                            "--clang-tidy",
                            "--header-insertion=never",
                            "--completion-style=detailed",
                            "--function-arg-placeholders=1",
                        }
                        if config and config.root_dir then
                            local cache_dir = clangd_42.ensure_compile_commands(config.root_dir, { notify = false })
                            if cache_dir then
                                table.insert(argv, "--compile-commands-dir=" .. cache_dir)
                            end
                        end
                        return vim.lsp.rpc.start(argv, dispatchers, {
                            cwd = config and config.cmd_cwd or nil,
                            env = config and config.cmd_env or nil,
                        })
                    end,
                    before_init = function(params, config)
                        local root = config and config.root_dir
                        if root then
                            local flags = clangd_42.build_fallback_flags(root)
                            config.init_options = config.init_options or {}
                            config.init_options.fallbackFlags = flags
                            if type(params.initializationOptions) == "table" then
                                params.initializationOptions.fallbackFlags = flags
                            end
                        end
                    end,
                    init_options = {
                        usePlaceholders = true,
                        completeUnimported = false,
                        clangdFileStatus = true,
                        -- .c 파일이 아직 없는 초기 헤더 작성 단계용 기본 C 플래그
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
                    capabilities = require("blink.cmp").get_lsp_capabilities({
                        offsetEncoding = { "utf-16" },
                    }),
                })

                -- [42 모드] Python Linter / Formatter LSP (Ruff: 42 flake8 79자 기준 적용)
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

                -- [42 모드] Python Type Checker / Completion / Navigation LSP (.venv 자동 감지)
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

                ensure_installed = {
                    "lua_ls",
                    "clangd",
                    "ruff",
                    "basedpyright",
                }
            else
                -- [cpp / cpp_debug 모드] C / C++ Language Server
                vim.lsp.config("clangd", {
                    cmd = {
                        "clangd",
                        "--background-index",
                        "--clang-tidy",
                        "--header-insertion=iwyu",
                        "--completion-style=detailed",
                        "--function-arg-placeholders",
                        "--fallback-style=llvm",
                    },
                    init_options = {
                        usePlaceholders = true,
                        completeUnimported = true,
                        clangdFileStatus = true,
                    },
                    capabilities = require("blink.cmp").get_lsp_capabilities({
                        offsetEncoding = { "utf-16" },
                    }),
                })

                ensure_installed = {
                    "lua_ls",
                    "clangd",
                    "neocmake",
                }
            end

            -- 전역 진단 탐색 단축키 (LSP + Norminette 등 비-LSP 진단 통합)
            -- _debug 모드에서는 <leader>d* 가 DAP 접두사이므로 충돌 방지를 위해 <leader>dd 사용
            local diag_float_lhs = is_debug and "<leader>dd" or "<leader>d"
            vim.keymap.set("n", diag_float_lhs, vim.diagnostic.open_float, {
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

                    if is_42 then
                        -- Ruff의 hover는 비활성화하여 basedpyright의 hover와 중복 방지
                        if client and client.name == "ruff" then
                            client.server_capabilities.hoverProvider = false
                        end

                        -- 42 모드 C 포맷팅은 c_formatter_42 전담 (clangd LLVM 포맷 충돌 방지)
                        if client and client.name == "clangd" then
                            client.server_capabilities.documentFormattingProvider = false
                            client.server_capabilities.documentRangeFormattingProvider = false
                        end
                    end

                    local function map(m, lhs, rhs, desc)
                        vim.keymap.set(m, lhs, rhs, {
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

                    -- clangd-specific mappings
                    if client and client.name == "clangd" then
                        local suffix = is_42 and "(C)" or "(C/C++)"
                        map("n", "<leader>ch", "<cmd>ClangdSwitchSourceHeader<cr>", "Switch Source/Header " .. suffix)
                        map("n", "<leader>cA", "<cmd>ClangdAST<cr>", "Show AST " .. suffix)
                        map("n", "<leader>ci", "<cmd>ClangdSymbolInfo<cr>", "Symbol Info " .. suffix)
                        map("n", "<leader>cth", "<cmd>ClangdTypeHierarchy<cr>", "Type Hierarchy " .. suffix)
                    end
                end,
            })

            -- Mason LSP integration
            require("mason-lspconfig").setup({
                ensure_installed = ensure_installed,
                automatic_enable = true,
            })
        end,
    },
}
