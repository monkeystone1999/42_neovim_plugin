# Neovim Configuration

## Description

[lazy.nvim](https://github.com/folke/lazy.nvim) 기반의 개인 Neovim 설정입니다. **C (42 Norm)**, **Python (Ruff + basedpyright)**, **Lua 설정 작성**을 중심으로 불필요한 플러그인을 정리하여 가볍고 일관된 개발 환경으로 구성되어 있습니다.

- **C (42 Norm) 개발**:
  - `.h` 파일 C 파일타입 고정(`vim.g.c_syntax_for_h = 1`), C/Makefile 하드 탭 4칸(`expandtab = false`) 및 탭·줄 끝 공백 시각화(`list`, `<leader>tl` 토글)
  - **`42-header.nvim`**: `<F1>` / `<leader>cH` / `:Stdheader`로 42 표준 헤더 자동 삽입 및 저장 시 `Updated` 자동 갱신
  - `clangd` (+ `clangd_extensions.nvim`): `lsp.lua`의 `fallbackFlags`로 `.h` 포함 C 파싱(`-xc`) 및 `-Wall -Wextra -Werror`, `-Iinclude(s)/inc` 기본 인식
  - **`c_formatter_42`**: `conform.nvim`을 통해 저장 시(`BufWritePre`) 42 Norm 자동 포맷팅
  - **`norminette`**: 자체 비동기 모듈([`lua/custom/norminette.lua`](./lua/custom/norminette.lua))이 열기 및 저장 직후(`BufWritePost`) 검사 결과를 `vim.diagnostic` / `trouble.nvim` / `lualine`으로 통합 표시
  - **Makefile 빠른 빌드**: `<leader>cm` (`make`), `<leader>cM` (`make re`), `:MakeBuild [target]` 비동기 실행 및 에러 시 Quickfix/Trouble 자동 열기
- **Python 개발**:
  - **`ruff`** (LSP + `conform.nvim`): 프로젝트별 `ruff.toml`/`pyproject.toml`이 없을 때 42 `flake8` 기준(79자, `E/W/F/I`) 기본 적용, 저장 시 import 정리(`ruff_organize_imports`) 및 포맷팅(`ruff_format`), `<leader>cF` 일괄 자동 수정(`ruff_fix`), `:PythonInit42Ruff`로 42 엄격 기준(타입·docstring 포함) `ruff.toml` 생성
  - **`basedpyright`**: 프로젝트 `.venv`/`venv`/`VIRTUAL_ENV` 자동 감지(`lua/custom/python_env.lua`), 타입 체크, 자동완성, 정의/참조 이동, 호버 문서
  - PEP 8 공백 4칸(`expandtab = true`), `<leader>rp`로 현재 파일을 감지된 `.venv`의 Python으로 분할 터미널에서 즉시 실행
- **자동완성 / 문법 / 편집 / 탐색**:
  - `blink.cmp` (+ `friendly-snippets`), `lazydev.nvim`, `nvim-treesitter` (`main`), `nvim-treesitter-context`, `nvim-treesitter-textobjects`, `mini.ai`, `mini.surround`, `nvim-autopairs`
  - `telescope.nvim` (+ `fzf-native`, `ui-select`), `mini.files` (+ Harpoon 사이드 패널), `dropbar.nvim`, `flash.nvim`, `harpoon` (`harpoon2`), `grug-far.nvim`, `which-key.nvim`
- **진단 / Git / UI / 자체 모듈**:
  - `trouble.nvim`, `todo-comments.nvim`, `gitsigns.nvim`, `diffview.nvim`, `lazygit.nvim`, `undotree`, `lualine.nvim`, `nvim-notify`, `indent-blankline.nvim`, `rainbow-delimiters.nvim`, `vim-illuminate`
  - `lua/custom/`: 탭(`tcd`) 단위 워크스페이스/세션 관리, 반응형 대시보드(Full/Half/Quarter + 백그라운드 프로세스 Takeover), 분할/플로팅 터미널, VSCode Dark+ 하이라이트, 비동기 Norminette 통합

### 구조

```text
.
├── init.lua              # 진입점 (lazy.nvim 부트스트랩, 커스텀 모듈 및 Norminette 초기화)
├── docs/                 # Neovim API 및 사용법 참고 문서
└── lua/
    ├── configs/          # options.lua (42 C / Python 들여쓰기·컬럼 가이드), keymaps.lua (플로팅 터미널 등)
    ├── custom/           # 워크스페이스, 반응형 대시보드, 상태바, 하이라이트, 분할 터미널, norminette.lua
    └── plugins/          # 기능별 lazy.nvim 플러그인 스펙
```

## Table of Contents

- [Description](#description)
- [Requirement](#requirement)
- [Format on Save & Diagnostics](#format-on-save--diagnostics)
- [Usage](#usage)

## Requirement

| 도구 | 버전 | 용도 | 필수 |
| :--- | :--- | :--- | :---: |
| `nvim` | `>= 0.11.0` (`0.12+` 권장) | 코어 에디터, 내장 LSP/Treesitter/Snippet | ✅ |
| `git` | `>= 2.19.0` | `lazy.nvim` 부트스트랩, `gitsigns.nvim`, 플러그인 설치 | ✅ |
| `curl`, `tar`, `unzip`, `gzip` | - | 파서 / LSP / 바이너리 다운로드 및 압축 해제 | ✅ |
| `gcc` 또는 `clang`, `make` | - | Treesitter 파서, `telescope-fzf-native` 빌드 | ✅ |
| `tree-sitter` CLI | `>= 0.26.1` | `nvim-treesitter` (`main`) 파서 빌드 | ✅ |
| `rg` (ripgrep) | - | Telescope `live_grep`, `grug-far.nvim`, `todo-comments.nvim` | ✅ |
| `c_formatter_42` | - | C (42 Norm) 저장 시 자동 포맷팅 | C (42) |
| `norminette` | - | C (42 Norm) 비동기 진단 표시 | C (42) |
| `ruff` | - | Python 린트/포맷 (`mason.nvim` 또는 시스템 PATH) | Python |
| `lazygit` | - | `<leader>lg` Git TUI | 권장 |
| `fd` | - | Telescope `find_files` 고속 탐색 | 권장 |
| Nerd Font | v3+ | UI 아이콘 표시 (`nvim-web-devicons`, 진단 아이콘) | 권장 |

> `clangd`, `ruff`, `basedpyright`, `lua_ls`는 `mason-lspconfig.nvim`이 자동 설치합니다. Lua 포매터 `stylua`는 `:Mason`에서 설치할 수 있습니다.
> `c_formatter_42`와 `norminette`는 Python 패키지(`pipx` 또는 `pip`)로 설치해 `PATH`에서 실행 가능해야 합니다.

## Format on Save & Diagnostics

파일을 저장(`:w`)하면 아래 순서로 포맷팅과 진단이 자동 동작합니다.

- **C (`.c`, `.h`)**:
  1. `BufWritePre`: `conform.nvim`이 `c_formatter_42`로 42 Norm 포맷팅 수행 (`clangd` 포맷으로 폴백하지 않음)
  2. `BufWritePost`: `lua/custom/norminette.lua`가 저장된 파일에 `norminette`를 비동기 실행해 `Error` / `Notice`를 Neovim 진단(`vim.diagnostic`)에 반영
- **Python (`.py`)**:
  1. `BufWritePre`: `conform.nvim`이 `ruff_organize_imports` → `ruff_format` 순서로 자동 포맷팅 수행
  2. 저장/편집 즉시 `ruff` LSP(린트)와 `basedpyright` LSP(타입 체크)가 진단을 자동 갱신
- **Lua (`.lua`)**:
  - `BufWritePre`: `stylua` 포맷팅 수행 (미설치 시 `lua_ls` 폴백)

## Usage

기본 `<leader>`는 `Space`, `<localleader>`는 `\`입니다.

| 분류 | 키 | 동작 |
| :--- | :--- | :--- |
| **대시보드 / 워크스페이스** | `<leader>db` / `<leader>ws` | 반응형 대시보드 토글 / 워크스페이스 목록 관리 |
| **검색 (`Telescope` / `GrugFar`)** | `<leader>ff` / `fg` / `fb` / `ft` | 파일 / 텍스트(Grep) / 버퍼 / TODO 주석 검색 |
| | `<leader>fh` / `fr` / `:` | 도움말 / 최근 파일 / 명령어 팔레트 |
| | `<leader>sr` / `sw` / `sf` | 전역 / 현재 단어 / 현재 파일 검색 및 치환 |
| **탐색 / 이동 / 핀** | `<leader>e` / `<leader>;` | mini.files 플로팅 파일 탐색기(+Harpoon) / Dropbar 심볼 선택 |
| | `S` / `<C-s>` | Flash Treesitter 구문 선택 / 검색 중 라벨 점프 |
| | `<leader>ha` / `hh` / `hp` / `hn` | Harpoon 파일 고정 / 목록 토글 / 이전·다음 파일 |
| **포맷 / 42 Norm / Ruff** | `<leader>cf` / `<leader>tf` | 수동 포맷팅(`conform`) / 저장 시 자동 포맷 토글 |
| | `<leader>cF` | Python Ruff 자동 수정(`ruff_fix` + import 정리 + 포맷) |
| | `<leader>cn` / `<leader>tn` | Norminette 수동 실행 / Norminette 진단 토글 |
| | `<F1>` / `<leader>cH` | 42 표준 헤더 삽입/갱신 (`42-header.nvim`) |
| | `<leader>tl` | 탭/공백/줄 끝 공백 시각화(`list`) 토글 |
| **빌드 / 실행 (`42 C` / `Python`)** | `<leader>cm` / `<leader>cM` | Makefile 비동기 빌드(`make` / `make re`) + Quickfix |
| | `<leader>rp` | 현재 Python 파일 즉시 실행 (`.venv` 자동 감지) |
| **LSP / 진단 (`Trouble`)** | `gd` / `gD` / `gr` / `K` | 정의 / 선언 / 참조 / 호버 문서 |
| | `<leader>rn` / `<leader>ca` / `<leader>d` | 심볼 이름 변경 / 코드 액션 / 현재 줄 진단 팝업 |
| | `]d` / `[d` | 다음 / 이전 진단으로 이동 (LSP + Norminette 통합) |
| | `<leader>xx` / `xX` / `xs` / `xr` | 워크스페이스 진단 / 현재 파일 진단 / 심볼 트리 / LSP 참조 |
| **편집 (`Surround` / `Undotree`)** | `gsa` / `gsd` / `gsr` | 괄호·따옴표 추가 / 삭제 / 교체 (`mini.surround`) |
| | `<leader>a` / `<leader>A` | 다음 / 이전 함수 매개변수와 순서 교환 |
| | `<leader>u` | Undotree 실행 취소 히스토리 토글 |
| **Git (`Gitsigns` / `Diffview` / `LazyGit`)** | `<leader>lg` | LazyGit 플로팅 창 열기 |
| | `<leader>gdo` / `gdc` / `gdf` / `gdh` | Diffview 열기 / 닫기 / 현재 파일·전체 커밋 히스토리 |
| | `]h` / `[h`, `<leader>ghs` / `ghr` / `ghp` | Hunk 이동, 스테이징 / 되돌리기 / 인라인 미리보기 |
| **터미널** | `<leader>tt` / `<leader>tT` | 현재 pwd / 루트(`/`) 플로팅 터미널 토글 |
| | `<leader>wtv` / `<leader>wts` | 수직 / 수평 분할 터미널 열기 |

- 사용자 명령어: `:Stdheader`, `:MakeBuild [target]`, `:PythonRun`, `:PythonInit42Ruff`, `:FormatDisable[!]`, `:FormatEnable`, `:NorminetteRun`, `:NorminetteToggle`, `:Dashboard`, `:BufOnly`, `:Lazy`, `:Mason`, `:ConformInfo`
- 실시간 키맵 힌트는 `<leader>` 입력 후 대기하거나 `<leader>?`(버퍼 로컬 키맵)로 확인할 수 있습니다.
