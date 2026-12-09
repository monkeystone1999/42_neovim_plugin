# Neovim Configuration

## Description

[lazy.nvim](https://github.com/folke/lazy.nvim) 기반의 개인 Neovim 설정입니다.  
하나의 설정 안에서 **42 과정(`C`, `Python`)** 과 **개인 프로젝트(`C`, `C++`, `CMake`, `Lua`)** 가 서로 간섭하지 않도록 **도메인(`42` | `cpp`) × 작업 역할(`edit` | `debug`)의 2×2 모드 아키텍처**로 구성되어 있습니다.

- **2×2 모드 분리 & 즉시 전환** ([`lua/custom/mode.lua`](./lua/custom/mode.lua)):
  - 비활성 역할·모드의 플러그인 스펙에 `cond = false`를 자동 주입하여, 런타임 로드·키맵·autocmd 오버헤드를 0%로 격리하면서도 `:Lazy clean` 실행 시 디스크에서 삭제되지 않도록 보호합니다.
  - Neovim 0.12 내장 `:restart`와 임시 세션을 결합해 `<leader>md`(`:ModeToggle`) 또는 `:Mode <모드명>` 한 번으로 열려 있는 버퍼와 창 분할을 유지한 채 모드를 전환합니다.
- **42 과정 (`42` / `42_debug`)**:
  - `.h` 파일 C 고정(`c_syntax_for_h = 1`), C/Makefile 하드 탭 4칸(`expandtab = false`) 및 탭·공백 시각화(`list`, `<leader>tl`), `42-header.nvim`(`<F1>` / `<leader>cH`), 새 `README.md` 42 필수 섹션 자동 삽입(`readme42.lua`), 내장 과제 PDF 뷰어(`pdfviewer.lua`)
  - `clangd` C 전용 외부 캐시 `compile_commands.json` 자동 생성(`clangd_42.lua`: 저장소 오염 없이 전체 `.c`/`.h` 인덱싱, 헤더 자동 삽입 차단), 저장 시 `c_formatter_42` 자동 포맷 + 비동기 `norminette` 진단(`norminette.lua`), Python `ruff`(79자 기본, `:PythonInit42Ruff`) + `basedpyright`(`.venv` 자동 탐지)
  - `42_debug` 전환 시 Makefile 비동기 빌드(`<leader>cm`/`cM`/`cc`/`cC` → Trouble/Quickfix), 바이너리 실행(`<leader>cr`), `codelldb` DAP 디버깅, Valgrind 메모리·FD 누수 검사(`<leader>cv`), 제출 전 일괄 검증(`<leader>cR`: Norminette + `make fclean && make` + `git status`)
- **개인 C/C++ · Lua 프로젝트 (`cpp` / `cpp_debug`)**:
  - Norminette·42 헤더 등 42 제약을 모두 배제하고 C/C++ 공백 2칸(`expandtab = true`), `clangd`(`--header-insertion=iwyu`, `--fallback-style=llvm`) + `neocmake` 활성화
  - `cpp` 편집 모드: `clang-format` / `gersemi` / `stylua` 포맷팅, `neogen` Doxygen 주석 생성(`<leader>nf`/`nc`/`nF`), 등록 워크스페이스 전체를 볼트(`README.md` + `docs/`)로 실시간 동기화하는 `obsidian.nvim`(`:WorkspaceInitDocs`)
  - `cpp_debug` 전환 시 `cmake-tools.nvim`(Ninja 병렬 빌드) + `overseer.nvim` 빌드 패널 + CTest 단위 테스트 + `codelldb` DAP 디버깅 + 멀티 빌드 폴더의 최신(`mtime`) `compile_commands.json` 루트 자동 링크/복사 및 `clangd` 실시간 갱신
- **공통 코어 (`plugins/common/` & `lua/custom/`)**:
  - 자동완성·문법: `blink.cmp`(+ `friendly-snippets`), `lazydev.nvim`, `nvim-treesitter`(`main`), `nvim-treesitter-context`, `render-markdown.nvim`
  - 탐색·이동·창: `mini.files`(플로팅 탐색기 + 우측 Harpoon 패널 + 기본 zsh 스타일 브레이스 확장 및 자동 동기화), `winbuf.nvim`(분할 창별 독립 버퍼 바), `telescope.nvim`(`fzf-native`, `ui-select`), `flash.nvim`, `harpoon`(`harpoon2`), `portal.nvim`, `marks.nvim`
  - 진단·Git·세션: `trouble.nvim`, `todo-comments.nvim`, `gitsigns.nvim`, `diffview.nvim`, `lazygit.nvim`, `lualine.nvim`, 탭(`tcd`) 기반 워크스페이스/세션 관리자, 반응형 대시보드(백그라운드 Neovim 세션 Takeover 포함)

### 구조

```text
.
├── init.lua                    # 진입점 (mode 초기화, lazy.nvim 3계층 스펙 로드, 모드별 커스텀 모듈 연결)
├── install.sh                  # 필수/권장 외부 도구 버전 점검 스크립트
├── templates/
│   └── ruff_42.toml            # :PythonInit42Ruff 용 42 Python 엄격 규격 템플릿
├── docs/                       # 아키텍처 · 실사용 가이드 · Neovim Lua API 문서
│   └── Mode/                   # 모드별(42, 42_debug, cpp, cpp_debug) 전용 플러그인·키맵·차이점 문서
└── lua/
    ├── configs/                # options.lua (모드별 들여쓰기·.h 분기), keymaps.lua (플로팅 터미널·창 리사이즈)
    ├── custom/                 # mode.lua, 대시보드, 워크스페이스, 상태바, 분할 터미널, norminette/runner/pdfviewer/readme42
    └── plugins/
        ├── common/             # 4개 모드 공통 플러그인 (lsp, treesitter, mini_files, telescope, winbuf, git 등)
        ├── roles/
        │   ├── edit/           # 편집 역할 공유 (42 + cpp: conform, surround/autopairs/recorder, grug-far, text_obj, undotree)
        │   └── debug/          # 디버그 역할 공유 (42_debug + cpp_debug: nvim-dap, dap-ui, virtual-text, codelldb)
        └── modes/
            ├── ft42/           # 42 고유 (42-header.nvim)
            ├── cpp/            # cpp 고유 (neogen Doxygen, obsidian.nvim)
            └── cpp_debug/      # cpp_debug 고유 (cmake-tools.nvim, overseer.nvim)
```

---

## Table of Contents

- [Description](#description)
- [Mode System & Documentation](#mode-system--documentation)
- [Requirement](#requirement)
- [Format on Save & Diagnostics](#format-on-save--diagnostics)
- [Quick Usage](#quick-usage)

---

## Mode System & Documentation

기본 시작 모드는 마지막으로 선택한 모드(`stdpath("state")/nvim_mode`, 최초 기본값 `42`)이며, 일회성 실행은 `NVIM_MODE=cpp nvim`처럼 환경변수로도 지정할 수 있습니다.

### 1. 모드별 가이드 (`docs/Mode/`)

각 모드의 전용 플러그인, 고유 단축키, 그리고 **`common` 모듈이지만 모드에 따라 키맵·동작이 달라지는 항목**은 아래 문서에 상세히 정리되어 있습니다.

| 모드 (`:Mode <이름>`) | 상태바 뱃지 | 대상 및 핵심 구성 | 상세 문서 |
| :--- | :---: | :--- | :--- |
| **`42`** | `󰒓 42` | 42 C/Python 코드 편집, `42-header`, `c_formatter_42`, `norminette`, Ruff 79자, 내장 PDF 뷰어, 42 `README.md` | **[`docs/Mode/42.md`](./docs/Mode/42.md)** |
| **`42_debug`** | `󰃤 42:DBG` | 42 Makefile 빌드·클린, 바이너리 실행, `codelldb` DAP, Valgrind 누수 검사, 제출 전 일괄 검증(`ReleaseCheck42`) | **[`docs/Mode/42_debug.md`](./docs/Mode/42_debug.md)** |
| **`cpp`** | `󰒓 CPP` | C/C++/Lua 편집, LLVM/IWYU `clangd`, `clang-format`/`gersemi`, Doxygen(`neogen`), 워크스페이스 `obsidian.nvim` 연동 | **[`docs/Mode/cpp.md`](./docs/Mode/cpp.md)** |
| **`cpp_debug`** | `󰃤 CPP:DBG` | CMake(Ninja 병렬 빌드), Overseer, CTest, `codelldb` DAP, 멀티 빌드 폴더 `compile_commands.json` 최신(`mtime`) 동기화 | **[`docs/Mode/cpp_debug.md`](./docs/Mode/cpp_debug.md)** |

### 2. 전체 문서 안내 (`docs/`)

- **[`docs/Preface.md`](./docs/Preface.md)**: 전체 문서 목차, `lua/custom/` 자체 아키텍처 요약 및 설계 노트
- **[`docs/Usage.md`](./docs/Usage.md)**: 모드 전환 시스템 및 전 모드 공통 단축키·패널 조작법 총정리
- **[`docs/Plugins.md`](./docs/Plugins.md)**: 3계층(Common · Role · Mode) 플러그인 구조, `cond = false` 보호 원리 및 의존성 다이어그램
- **[`docs/Keymaps.md`](./docs/Keymaps.md)**: `which-key` 팝업에서 숨겨진(`desc` 제외) 단축키 및 보조 패널 로컬 키맵 일람
- **[`docs/TextObjectsMotion.md`](./docs/TextObjectsMotion.md)**: 구문 텍스트 객체(`af`, `ac`, `aa`, `ao`, `a<`, `ih`) 및 모션·인자 스왑 가이드
- **Lua API 레퍼런스**: [`docs/Options.md`](./docs/Options.md) (`vim.opt` 및 모드별 옵션 분기) · [`docs/Autocmds.md`](./docs/Autocmds.md) · [`docs/Buffers.md`](./docs/Buffers.md)

---

## Requirement

`./install.sh`를 실행하면 현재 시스템에 필수 및 권장 도구가 설치되어 있는지 바로 점검할 수 있습니다.

| 도구 | 버전 | 용도 | 필요 범위 |
| :--- | :--- | :--- | :---: |
| `nvim` | `>= 0.12.0` 권장 (`>= 0.11.0`) | 코어 에디터, 내장 LSP/Treesitter/Snippet 및 `:restart` 즉시 모드 전환 | ✅ 공통 |
| `git` | `>= 2.19.0` | `lazy.nvim` 부트스트랩, `gitsigns.nvim`, `diffview.nvim` | ✅ 공통 |
| `curl`, `tar`, `unzip`, `gzip` | - | 파서 / LSP / 디버거 바이너리 다운로드 및 압축 해제 | ✅ 공통 |
| `gcc`/`g++` 또는 `clang`/`clang++`, `make` | - | Treesitter 파서 및 `telescope-fzf-native` 컴파일, Makefile 빌드 | ✅ 공통 |
| `tree-sitter` CLI | `>= 0.26.1` | `nvim-treesitter` (`main`) 파서 빌드 | ✅ 공통 |
| `rg` (ripgrep) | - | Telescope `live_grep`, `grug-far.nvim`, `todo-comments.nvim` | ✅ 공통 |
| `c_formatter_42`, `norminette` | - | 42 C 자동 포맷팅 및 비동기 Norm 진단 (`pipx` / `pip`) | `42*` |
| `pdftoppm`, `pdftotext` (`poppler-utils`) | - | `42` 모드 내장 과제 PDF 이미지/텍스트 뷰어 | `42` (권장) |
| `valgrind` | - | `42_debug` 모드 `<leader>cv` 메모리·FD 누수 검사 | `42_debug` (권장) |
| `cmake`, `ninja` | `>= 3.20.0` | `cpp_debug` 모드 CMake 고속 병렬 빌드 및 `compile_commands.json` 생성 | `cpp*` |
| `lazygit`, `fd`, Nerd Font (v3+) | - | `<leader>lg` Git TUI, 고속 파일 탐색, UI 아이콘 렌더링 | 권장 |

> - **Mason 자동 설치**: `42*` 모드에서는 `lua_ls`, `clangd`, `ruff`, `basedpyright`, `cpp*` 모드에서는 `lua_ls`, `clangd`, `neocmake`, 그리고 `*_debug` 모드에서는 `codelldb`가 자동 설치됩니다.
> - 포매터 바이너리(`stylua`, `clang-format`, `gersemi`)는 `:Mason` 또는 시스템 패키지 매니저로 설치할 수 있습니다.

---

## Format on Save & Diagnostics

- **편집 모드 (`42`, `cpp`) — 저장(`:w`) 시 자동 포맷 (`conform.nvim`)**:
  - **`42` 모드**:
    - **C (`.c`, `.h`)**: `BufWritePre`에서 `c_formatter_42`로 포맷팅(`clangd` 포맷 폴백 차단) → `BufWritePost`에서 `norminette`를 비동기 실행해 `vim.diagnostic` 갱신
    - **Python (`.py`)**: `ruff_organize_imports` → `ruff_format`(프로젝트 설정 없을 시 79자 자동 적용) 실행, `ruff` + `basedpyright` LSP 실시간 진단
  - **`cpp` 모드**:
    - **C / C++**: `clang-format`(미설치 시 `clangd` LLVM 폴백), **CMake**: `gersemi`, **Lua**: `stylua`
- **디버그 모드 (`42_debug`, `cpp_debug`)**:
  - 빌드·테스트·디버깅 도중 코드가 의도치 않게 재포맷되지 않도록 `conform.nvim`을 로드하지 않으며, LSP 진단(및 `42_debug`의 `norminette` 진단)만 실시간으로 동작합니다.

---

## Quick Usage

기본 `<leader>`는 **`Space`**, `<localleader>`는 **`\`** 입니다.  
아래 표는 **모드 전환 및 전 모드 공통 핵심 단축키** 요약이며, 모드별 전용 단축키(빌드·CMake·DAP·Norminette·Doxygen·Obsidian·PDF 등)는 각 [`docs/Mode/*.md`](#1-모드별-가이드-docsmode)를 참고하세요.

| 분류 | 키 / 명령어 | 동작 |
| :--- | :--- | :--- |
| **모드 전환 (`Mode`)** | **`<leader>md`** / `:ModeToggle[!]` | 현재 도메인 내 **`edit` ↔ `debug` 즉시 전환** (`42` ↔ `42_debug`, `cpp` ↔ `cpp_debug`) |
| | **`<leader>mm`** / `:Mode [이름]` | 대화형 모드 선택 UI 열기 / 지정 모드로 세션 유지 재시작(`<Tab>` 자동완성) |
| **대시보드 / 워크스페이스** | `<leader>db` / `<leader>ws` | 반응형 대시보드 토글 / 플로팅 워크스페이스 목록 관리 |
| **창별 버퍼 (`Winbuf`)** | `<S-h>` / `<S-l>`, `<A-h>` / `<A-l>`, `<C-w>s` / `<C-w>v` | 현재 창 버퍼 순환, 버퍼 탭 좌·우 순서 변경, 아래·오른쪽 분할 창으로 이동/분할 |
| | `<leader>bd` / `<leader>bD` | 현재 창에서 버퍼 닫기 / 분할 창 닫기(고아 버퍼 정리) |
| | `<C-Up/Down>` / `<C-Left/Right>` | 분할 창 높이 / 너비 조절 |
| **탐색기 (`mini.files`)** | `<leader>e` (`<Tab>`) | 플로팅 탐색기 열기/닫기 (우측 Harpoon 사이드 패널과 `<Tab>` 포커스 전환) |
| | 버퍼 편집 (`mini.files` 내부) | 기본 zsh 스타일 브레이스 확장(예: `ft_{atoi,split}.c`) 생성 및 자동 동기화 (`InsertLeave` / 닫기 / `:w` / `=`) |
| **검색 (`Telescope`)** | `<leader>ff` / `fg` / `fb` / `fr` | 파일 / 실시간 Grep / 열린 버퍼 / 최근 파일 검색 |
| | `<leader>fs` / `fS` / `ft` / `:` | 파일 심볼 / 워크스페이스 심볼 / TODO 주석 / 명령어 팔레트 |
| **이동 · 핀 (`Flash`/`Harpoon`/`Portal`)** | `s`, `[x` | Flash Treesitter 구문 노드 선택, 상위 스코프 선언 줄 점프 |
| | `<leader>ha` / `hh` | Harpoon 현재 파일 고정 / 목록 편집 |
| | `<leader>jo` / `ji` (`jO` / `jI`) | Portal Jumplist (Changelist) 미니 미리보기 점프 |
| **LSP · 진단 (`Trouble`)** | `gd` / `gD` / `gr` / `K` | 정의 / 선언 / 참조 / 호버 문서 |
| | `<leader>rn` / `<leader>ca` / `<leader>th` | 심볼 이름 변경 / 코드 액션 / Inlay Hints 토글 |
| | **`<leader>d`** (`edit`) / **`<leader>dd`** (`debug`) | 현재 줄 진단 플로팅 팝업 (`]d` / `[d`로 다음·이전 진단 이동) |
| | `<leader>ch` / `cA` / `ci` / `cth` | `clangd` 소스↔헤더 전환 / AST / 심볼 정보 / 타입 계층 구조 |
| | `<leader>xx` / `xX` / `xs` / `xr` | 워크스페이스 진단 / 현재 파일 진단 / 심볼 트리 / LSP 참조 패널 |
| **Git (`Gitsigns`/`Diffview`/`LazyGit`)** | `<leader>lg` | LazyGit 플로팅 창 열기 |
| | `<leader>gdo` / `gdc` / `gdf` / `gdh` | Diffview 열기 / 닫기 / 현재 파일·전체 커밋 히스토리 |
| | `]h` / `[h`, `<leader>ghs` / `ghr` / `ghp` | Hunk 이동, 스테이징 / 되돌리기 / 인라인 미리보기 |
| **터미널 / 토글** | `<leader>tt` / `<leader>tT` | 현재 `pwd` / 루트(`/`) 플로팅 터미널 토글 |
| | `<leader>wtv` / `<leader>wts` | 수직 / 수평 분할 터미널 열기 |
| | `<leader>tl` / `<leader>tm` | 탭·공백 기호(`list`) 시각화 토글 / Markdown 렌더링 토글 |

- 실시간 키맵 가이드는 `<Space>` 입력 후 잠시 대기하거나 **`<leader>?`** (버퍼 로컬 키맵)로 언제든 확인할 수 있으며, 전체 상세 사용법은 **[`docs/Usage.md`](./docs/Usage.md)** 로 이어집니다.
