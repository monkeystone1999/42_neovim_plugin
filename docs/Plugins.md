# Plugin Architecture & Dependencies (플러그인 계층 구조와 의존성 원리)

이 문서는 `lua/plugins/` 아래의 **3계층(Common · Role · Mode) 플러그인 구조**, 비활성 모드 보호 메커니즘(`cond = false`), 그리고 플러그인 간 의존성·데이터 흐름을 설명합니다.

---

## 1. 3계층 모드 기반 플러그인 아키텍처

[`lua/custom/mode.lua`](../lua/custom/mode.lua)의 `build_lazy_spec()`는 현재 활성 모드(`42`, `42_debug`, `cpp`, `cpp_debug`)에 맞춰 `lazy.nvim`에 아래 3계층으로 스펙을 전달합니다.

1. **`lua/plugins/common/`** — 4개 모드 모두에서 항상 로드되는 기반 계층 (LSP, 자동완성, Treesitter, 탐색기, Telescope, Git, 상태바, Winbar, Trouble 등. 내부에서 `mode.is_42()` / `mode.is_debug()`로 세부 옵션·키맵 분기)
2. **`lua/plugins/roles/{edit,debug}/`** — 작업 역할 계층
   - `roles/edit/` ([`42`](./Mode/42.md), [`cpp`](./Mode/cpp.md) 공유): `conform.nvim`, `mini.surround`, `nvim-autopairs`, `nvim-recorder`, `grug-far.nvim`, `nvim-treesitter-textobjects`, `mini.ai`, `undotree`
   - `roles/debug/` ([`42_debug`](./Mode/42_debug.md), [`cpp_debug`](./Mode/cpp_debug.md) 공유): `nvim-dap`, `nvim-dap-ui`, `nvim-nio`, `nvim-dap-virtual-text`, `mason-nvim-dap.nvim`
3. **`lua/plugins/modes/{ft42,ft42_debug,cpp,cpp_debug}/`** — 개별 모드 전용 계층
   - `modes/ft42/` ([`42`](./Mode/42.md)): `42-header.nvim`
   - `modes/cpp/` ([`cpp`](./Mode/cpp.md)): `neogen` (`doxygen.lua`), `obsidian.nvim`
   - `modes/cpp_debug/` ([`cpp_debug`](./Mode/cpp_debug.md)): `overseer.nvim`, `cmake-tools.nvim`

> **`cond = false` 보호 원리**: 비활성 Role·Mode 폴더를 `lazy.setup()`에서 아예 제외하면 `:Lazy clean` 실행 시 해당 플러그인이 디스크에서 삭제됩니다. `mode.lua`는 비활성 폴더의 스펙을 읽어 `enabled`는 건드리지 않고 **`cond = false`만 재귀 주입**하므로, **디스크 설치본은 안전하게 유지되면서 런타임 로드·키맵·autocmd 오버헤드는 0%** 로 격리됩니다.

---

## 2. 플러그인들이 서로를 의존하게 만드는 4가지 방식

### ① 로드 순서 보장 (`dependencies`)
플러그인 스펙에 `dependencies`를 선언하면 부모 플러그인 로드 직전에 의존성 플러그인이 먼저 `runtimepath`에 올라가고 초기화됩니다. 부모가 지연 로드(`VeryLazy`, `ft`, `keys`, `cmd`)이거나 비활성 모드(`cond = false`)면 전용 의존성도 함께 지연·억제되어 시작 속도를 지킵니다.

### ② 설정 테이블 병합 (`opts` Spec Merging)
`lazy.nvim`은 여러 스펙 파일이 같은 플러그인을 참조해도 `opts`를 병합한 뒤 `config(_, opts)`를 한 번만 실행합니다.
- 예: [`common/telescope.lua`](../lua/plugins/common/telescope.lua)의 기본 설정 위에 [`common/ui-select.lua`](../lua/plugins/common/ui-select.lua)가 `extensions["ui-select"]`만 병합하여 기존 설정을 덮어쓰지 않고 확장합니다.

### ③ 런타임 API · Capabilities · 커스텀 모듈 연동
- **LSP ↔ 자동완성**: [`common/lsp.lua`](../lua/plugins/common/lsp.lua)가 `blink.cmp`의 `get_lsp_capabilities()`를 `vim.lsp.config("*", ...)`에 주입합니다.
- **CMake ↔ Overseer & DAP (`cpp_debug`)**: [`modes/cpp_debug/cmake.lua`](../lua/plugins/modes/cpp_debug/cmake.lua)의 `cmake-tools.nvim`은 빌드를 `overseer.nvim`에 위임하고, 디버깅은 [`roles/debug/dap.lua`](../lua/plugins/roles/debug/dap.lua)의 `codelldb`를 호출하며, 최신 `compile_commands.json` 갱신 시 `clangd`에 `workspace/didChangeWatchedFiles` 알림을 직접 보냅니다.
- **자체 모듈 연동**:
  - [`common/winbuf.lua`](../lua/plugins/common/winbuf.lua)는 `42` 모드의 [`custom/pdfviewer.lua`](../lua/custom/pdfviewer.lua) 버퍼의 전용 페이지 상태 Winbar를 덮어쓰지 않도록 렌더링 예외 처리를 수행합니다.
  - [`modes/cpp/obsidian.lua`](../lua/plugins/modes/cpp/obsidian.lua)는 [`custom/bases/workspace.lua`](../lua/custom/bases/workspace.lua)와 콜백으로 연결되어 워크스페이스 추가·변경 시 볼트 목록을 실시간 갱신합니다.

### ④ 외부 바이너리 및 파서 매니저
- **`mason.nvim`**: LSP(`mason-lspconfig.nvim` — `42*`: `lua_ls, clangd, ruff, basedpyright` / `cpp*`: `lua_ls, clangd, neocmake`) 및 디버거(`mason-nvim-dap.nvim` — `codelldb`) 바이너리 관리
- **`nvim-treesitter` (`main`)**: 모드별 언어 파서 컴파일 및 `treesitter-context`, `treesitter-textobjects`, `mini.ai`, `render-markdown`, `neogen`, `nvim-autopairs`에 구문 트리 제공

---

## 3. 플러그인 의존성 관계도

```mermaid
flowchart LR
    subgraph Layers["모드 로더 (custom/mode.lua)"]
        ModeLoader["mode.build_lazy_spec()"]
    end

    subgraph Core["공통 기반 라이브러리"]
        Plenary["plenary.nvim"]
        Devicons["nvim-web-devicons"]
        Nio["nvim-nio"]
    end

    subgraph TS["구문 분석 (Treesitter 계층)"]
        Treesitter["nvim-treesitter (main)"]
        TSContext["nvim-treesitter-context"]
        RenderMD["render-markdown.nvim"]
        TSTextObj["nvim-treesitter-textobjects (edit)"]
        MiniAI["mini.ai (edit)"]
        Autopairs["nvim-autopairs (edit)"]
        Neogen["neogen (cpp)"]
    end

    subgraph SearchUI["탐색 & UI 계층 (common / cpp)"]
        FzfNative["telescope-fzf-native.nvim"]
        Telescope["telescope.nvim"]
        UiSelect["telescope-ui-select.nvim"]
        MiniFiles["mini.files"]
        Harpoon["harpoon (v2)"]
        Winbuf["winbuf.nvim"]
        Notify["nvim-notify"]
        Recorder["nvim-recorder (edit)"]
        Obsidian["obsidian.nvim (cpp)"]
    end

    subgraph LSPDAP["LSP (common) · 포맷 (edit) · 빌드/디버그 (debug)"]
        Mason["mason.nvim"]
        LspConfig["nvim-lspconfig"]
        ClangdExt["clangd_extensions.nvim"]
        Snippets["friendly-snippets"]
        LazyDev["lazydev.nvim"]
        Blink["blink.cmp"]
        MasonLsp["mason-lspconfig.nvim"]
        Conform["conform.nvim (edit)"]
        Header42["42-header.nvim (42)"]
        Overseer["overseer.nvim (cpp_debug)"]
        CMake["cmake-tools.nvim (cpp_debug)"]
        MasonDap["mason-nvim-dap.nvim (debug)"]
        DapUI["nvim-dap-ui (debug)"]
        DapVirt["nvim-dap-virtual-text (debug)"]
        Dap["nvim-dap (debug)"]
    end

    ModeLoader --> Treesitter
    ModeLoader --> MasonLsp
    ModeLoader --> Conform
    ModeLoader --> Dap
    ModeLoader --> Header42
    ModeLoader --> Obsidian
    ModeLoader --> CMake

    Treesitter --> TSContext
    Treesitter --> RenderMD
    Treesitter --> TSTextObj
    TSTextObj --> MiniAI
    Treesitter -.-> Autopairs
    Treesitter --> Neogen

    Plenary --> Telescope
    FzfNative --> Telescope
    Telescope --> UiSelect
    Plenary --> Harpoon
    Harpoon -.-> MiniFiles
    Devicons --> MiniFiles
    Devicons --> Winbuf
    Devicons --> RenderMD
    Notify --> Recorder
    Plenary --> Obsidian
    Telescope --> Obsidian
    RenderMD --> Obsidian

    Snippets --> Blink
    LazyDev -.-> Blink
    Mason --> MasonLsp
    LspConfig --> MasonLsp
    ClangdExt --> MasonLsp
    Blink --> MasonLsp

    Plenary --> CMake
    Overseer --> CMake
    Mason --> MasonDap
    MasonDap --> Dap
    Nio --> DapUI
    DapUI --> Dap
    DapVirt --> Dap
    Dap -.-> CMake
```

---

## 4. 계층·파일별 플러그인 일람 (`lua/plugins/`)

### A. Common 계층 (`lua/plugins/common/` — 전 모드 활성)

| 설정 파일 | 포함 플러그인 | 활성 조건 / 트리거 | 핵심 역할 (모드 분기 포함) |
| :--- | :--- | :--- | :--- |
| [`lsp.lua`](../lua/plugins/common/lsp.lua) | `mason.nvim`, `nvim-lspconfig`, `clangd_extensions.nvim`, `mason-lspconfig.nvim` | 기본 로드 (`clangd_extensions`: `42*`=`c`, `cpp*`=`c,cpp,objc,objcpp`) | 모드별 LSP(`42*`: `clangd` C전용+외부 캐시 `compile_commands`+`ruff`+`basedpyright` / `cpp*`: `clangd` C/C+++`neocmake`) 및 진단 키맵(`edit`: `<leader>d` / `debug`: `<leader>dd`) |
| [`lazydev.lua`](../lua/plugins/common/lazydev.lua) | `lazydev.nvim`, `blink.cmp` | `ft=lua` / 기본 로드 | Neovim Lua 타입 추론 및 자동완성·스니펫(`friendly-snippets`) |
| [`treesitter.lua`](../lua/plugins/common/treesitter.lua) | `nvim-treesitter` (`main`) | 즉시 로드 (`lazy = false`) | 공통 파서 + 모드별 파서(`42*`: `python` / `cpp*`: `cpp, cmake`) 자동 설치 |
| [`treesitter-context.lua`](../lua/plugins/common/treesitter-context.lua) | `nvim-treesitter-context` | `BufReadPost`, `BufNewFile` | 상단 스코프 고정 및 C 전처리기 쿼리 확장 (대용량·`.pb.*`·`moc_*` 자동 제외) |
| [`mini_files.lua`](../lua/plugins/common/mini_files.lua) | `mini.files` | 즉시 로드 (`<leader>e`) | 플로팅 컬럼 탐색기 + 우측 Harpoon 패널(`<Tab>`) + 기본 zsh 브레이스 확장 및 자동 동기화 |
| [`telescope.lua`](../lua/plugins/common/telescope.lua) | `telescope.nvim`, `telescope-fzf-native.nvim` | 기본 로드 (`<leader>f*`) | 파일·Grep·버퍼·심볼·마크·점프리스트·명령어 퍼지 파인더 |
| [`ui-select.lua`](../lua/plugins/common/ui-select.lua) | `telescope-ui-select.nvim` | `VeryLazy` | `vim.ui.select`(모드 선택, 코드 액션, CMake 타겟 선택) Telescope 드롭다운 대체 |
| [`navigation.lua`](../lua/plugins/common/navigation.lua) | `flash.nvim`, `harpoon` (`harpoon2`), `marks.nvim`, `portal.nvim` | `VeryLazy` / 키 입력 시 | Treesitter 구문 라벨 선택(`s`), 워크스페이스별 파일 핀(`<leader>ha`/`hh`), 마크 사인 시각화, Jumplist/Changelist 미리보기 |
| [`winbuf.lua`](../lua/plugins/common/winbuf.lua) | `winbuf.nvim` | `VeryLazy` | 분할 창별 독립 Winbar 버퍼 관리 (`<S-h/l>`, `<A-h/l>` 순서 변경, `<C-w>s/v` 분할 이동, `<leader>bd/bD`, PDF 뷰어 예외 처리) |
| [`dropbox.lua`](../lua/plugins/common/dropbox.lua) | `dropbar.nvim` | **`enabled = false`** | `winbuf.nvim`과의 Winbar 충돌 방지를 위해 비활성화 |
| [`bufferline.lua`](../lua/plugins/common/bufferline.lua) | `lualine.nvim` | `VeryLazy` | 전역 상태바 ([`custom/bases/lualine.lua`](../lua/custom/bases/lualine.lua): 모드 뱃지, 워크스페이스, `cpp_debug` CMake, 매크로, `42*` Norminette) |
| [`trouble.lua`](../lua/plugins/common/trouble.lua) | `trouble.nvim`, `todo-comments.nvim` | `:Trouble`, 파일 열 때, `<leader>x*` | 진단·심볼·LSP 참조·Quickfix·TODO 통합 패널 |
| [`gitsigns.lua`](../lua/plugins/common/gitsigns.lua) | `gitsigns.nvim` | `BufReadPre`, `BufNewFile` | Git 거터 사인, Hunk 스테이징/리셋/미리보기, Blame, Diff |
| [`diffview.lua`](../lua/plugins/common/diffview.lua) | `diffview.nvim` | `:Diffview*`, `<leader>gd*` | 전체 변경사항 Diff 비교, 3-way 병합 뷰, 파일/전체 커밋 히스토리 |
| [`lazygit.lua`](../lua/plugins/common/lazygit.lua) | `lazygit.nvim` | `:LazyGit`, `<leader>lg` | 플로팅 LazyGit TUI |
| [`render-markdown.lua`](../lua/plugins/common/render-markdown.lua) | `render-markdown.nvim` | `ft=markdown`, `<leader>tm` | 마크다운 인라인 렌더링 (`blink.cmp` 완성 연동, LaTeX 경고 비활성) |
| [`snacks.lua`](../lua/plugins/common/snacks.lua) | `snacks.nvim` | 즉시 로드 (`priority = 1000`) | Kitty 그래픽 프로토콜 기반 PNG 이미지 렌더링 (`42` 모드 PDF 뷰어 백엔드) |
| [`ui_enhancements.lua`](../lua/plugins/common/ui_enhancements.lua) | `indent-blankline.nvim`, `rainbow-delimiters.nvim`, `vim-illuminate` | `BufReadPost`, `BufNewFile` | 들여쓰기 스코프 선, 괄호 단계별 색상, 동일 심볼 하이라이트 |
| [`notify.lua`](../lua/plugins/common/notify.lua) | `nvim-notify` | `VeryLazy` | 우측 상단 알림 팝업 (`vim.notify` 교체) |
| [`which-key.lua`](../lua/plugins/common/which-key.lua) | `which-key.nvim` | `VeryLazy`, `<leader>?` | 현재 활성 모드에 맞춰 동적으로 그룹 스펙을 구성하는 키맵 가이드 |

### B. Role 계층 (`lua/plugins/roles/` — `edit` vs `debug` 분기)

| 레이어 | 설정 파일 | 포함 플러그인 | 활성 모드 | 핵심 역할 |
| :--- | :--- | :--- | :---: | :--- |
| **`roles/edit`** | [`conform.lua`](../lua/plugins/roles/edit/conform.lua) | `conform.nvim` | `42`, `cpp` | 저장 시 자동 포맷 (`42`: `c_formatter_42`+`ruff` 79자+`<leader>cF` / `cpp`: `clang-format`+`gersemi`) |
| **`roles/edit`** | [`editing.lua`](../lua/plugins/roles/edit/editing.lua) | `mini.surround`, `nvim-autopairs`, `nvim-recorder` | `42`, `cpp` | `gs*` 괄호 편집, 자동 괄호 닫기(`<M-e>`), 슬롯 기반 매크로(`q`/`Q`/`<A-q>`) |
| **`roles/edit`** | [`search_replace.lua`](../lua/plugins/roles/edit/search_replace.lua) | `grug-far.nvim` | `42`, `cpp` | 프로젝트/단어/파일 검색 및 일괄 치환 (`<leader>sr`/`sw`/`sf`) |
| **`roles/edit`** | [`text_obj.lua`](../lua/plugins/roles/edit/text_obj.lua) | `nvim-treesitter-textobjects`, `mini.ai` | `42`, `cpp` | 구문 텍스트 객체(`af`,`ac`,`aa`,`ao`,`a<`) 및 함수/클래스/인자 점프·스왑 |
| **`roles/edit`** | [`undotree.lua`](../lua/plugins/roles/edit/undotree.lua) | `undotree` | `42`, `cpp` | Undo 분기 트리 시각화 (`<leader>u`) |
| **`roles/debug`** | [`dap.lua`](../lua/plugins/roles/debug/dap.lua) | `nvim-dap`, `nvim-dap-ui`, `nvim-nio`, `nvim-dap-virtual-text`, `mason-nvim-dap.nvim` | `42_debug`, `cpp_debug` | `codelldb` 자동 설치, 바이너리 자동 탐색·인자 기억 런처, 중단점(`<leader>bp/bP/bl`) 및 디버거 UI |

### C. Mode 고유 계층 (`lua/plugins/modes/`)

| 모드 폴더 | 설정 파일 | 포함 플러그인 | 활성 모드 | 핵심 역할 |
| :--- | :--- | :--- | :---: | :--- |
| **`modes/ft42`** | [`42header.lua`](../lua/plugins/modes/ft42/42header.lua) | `42-header.nvim` | `42` | 42 표준 헤더 삽입(`<F1>`, `<leader>cH`, `:Stdheader`) 및 자동 갱신 |
| **`modes/cpp`** | [`doxygen.lua`](../lua/plugins/modes/cpp/doxygen.lua) | `neogen` | `cpp` | C/C++/Lua Doxygen 주석 템플릿 생성 (`<leader>nf`/`nc`/`nF`) |
| **`modes/cpp`** | [`obsidian.lua`](../lua/plugins/modes/cpp/obsidian.lua) | `obsidian.nvim` | `cpp` | 등록 워크스페이스 자동 볼트 연동 및 `docs/` 노트 관리 |
| **`modes/cpp_debug`** | [`cmake.lua`](../lua/plugins/modes/cpp_debug/cmake.lua) | `overseer.nvim`, `cmake-tools.nvim` | `cpp_debug` | Ninja 병렬 빌드, CTest, DAP 연동, 최신 `compile_commands.json` 루트 자동 동기화 |
