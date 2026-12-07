# Usage Guide (공통 사용법 & 모드 전환 가이드)

이 문서는 모든 모드에서 공통으로 사용하는 단축키·명령어·워크플로우와 **2×2 모드 전환 시스템**을 정리한 실전 가이드입니다.  
각 모드의 전용 플러그인, 고유 단축키, 공통 모듈의 모드별 동작 차이점은 아래 모드별 상세 문서에 분리되어 있습니다.

- 기본 `<leader>` 키는 **`Space`**, `<localleader>` 키는 **`\`** 입니다.
- 기억나지 않는 단축키는 노멀 모드에서 `<Space>`를 누르고 잠시 대기하거나, **`<leader>?`** 로 현재 버퍼의 로컬 키맵(`which-key`)을 확인할 수 있습니다.

---

## 1. 2×2 모드 전환 시스템 ([`lua/custom/mode.lua`](../lua/custom/mode.lua))

도메인(**`42` vs `cpp`**)과 작업 단계(**`edit` vs `debug`**)를 분리하여, 작업 목적에 필요한 플러그인과 키맵만 깨끗하게 로드합니다. 비활성 모드의 플러그인은 `cond = false`로 보호되므로 런타임에는 전혀 로드되지 않으면서 `:Lazy clean` 시 디스크에서 삭제되지 않습니다.

### 모드 매트릭스 및 상세 가이드

| 도메인 \ 역할 | **Editing (`role = "edit"`)** | **Debug / Build / Test / Release (`role = "debug"`)** |
| :--- | :--- | :--- |
| **42 과정 (`C` / `Python`)** | **[`42`](./Mode/42.md)** (`󰒓 42`)<br>Norminette · 42 Header · `c_formatter_42` · Ruff 79자 · PDF 뷰어 · 42 README | **[`42_debug`](./Mode/42_debug.md)** (`󰃤 42:DBG`)<br>Makefile 빌드 · 실행 · `codelldb` DAP · Valgrind · 제출 일괄 검증 |
| **개인 프로젝트 (`C` / `C++` / `Lua`)** | **[`cpp`](./Mode/cpp.md)** (`󰒓 CPP`)<br>`clang-format` · Doxygen(`neogen`) · Obsidian 볼트 연동 · 편집 도구 | **[`cpp_debug`](./Mode/cpp_debug.md)** (`󰃤 CPP:DBG`)<br>CMake(Ninja) · Overseer · CTest · `codelldb` DAP · `compile_commands` 자동 동기화 |

### 모드 전환 단축키 및 명령어

| 키 / 명령어 | 동작 |
| :--- | :--- |
| **`<leader>md`** 또는 `:ModeToggle[!]` | **현재 도메인 내에서 `edit` ↔ `debug` 즉시 전환** (`42` ↔ `42_debug`, `cpp` ↔ `cpp_debug`) |
| **`<leader>mm`** 또는 `:Mode` | 전체 모드 대화형 선택 UI(`vim.ui.select`) 열기 |
| `:Mode[!] <모드명>` (`<Tab>` 자동완성) | 지정한 모드로 전환 (미저장 버퍼 검사 후, 열린 파일·창 레이아웃 세션을 유지한 채 Neovim 0.12 `:restart` 실행. `!`는 미저장 검사 무시 강제 전환) |
| `NVIM_MODE=<모드명> nvim` | 셸에서 특정 모드를 지정해 일회성 실행 |

---

## 2. 대시보드 · 워크스페이스 · 창별 버퍼 관리

### 대시보드 & 워크스페이스 ([`dashboard.lua`](../lua/custom/dashboard/dashboard.lua), [`workspace.lua`](../lua/custom/bases/workspace.lua))

터미널 너비에 따라 **3단(Full, `>=160칸`) / 2단(Half, `80~159칸`) / 단일(Quarter, `<80칸`)** 레이아웃으로 자동 반응하는 대시보드와 탭(`tcd`) 단위 세션 관리자입니다.

| 키 / 명령어 | 동작 |
| :--- | :--- |
| `<leader>db` 또는 `:Dashboard` | 반응형 대시보드 열기 / 닫기 토글 |
| `<leader>ws` | 플로팅 워크스페이스 목록 창 열기 |
| `:WorkspaceInitDocs [이름]` | **([`cpp`](./Mode/cpp.md) 모드 전용)** 현재 `tcd` 경로에 `README.md` + `docs/` 생성 및 Obsidian 볼트 등록 |
| `:BufOnly` | 현재 보고 있는 버퍼만 남기고 나머지 일반 버퍼 일괄 정리 |

| 패널 | 키 | 동작 |
| :--- | :--- | :--- |
| **대시보드 공통** | 방향키 또는 `<C-h/j/k/l>` | 패널 간 포커스 이동 |
| | `t` (Half 모드) | 우측 패널을 `Vim/Nvim Processes` ↔ `Workspaces` 전환 |
| | `<Esc>` / `q` | 대시보드 또는 서브 패널 닫기 |
| **Project 패널** | `e` / `f` / `g` / `q` | `mini.files` 탐색기 / 파일 찾기 / 텍스트 검색 / Neovim 종료 |
| **Workspaces 패널** | `<CR>` / `s` / `a` | 선택한 워크스페이스 세션 로드 / 현재 스냅샷 저장 / 새 워크스페이스 추가 |
| | `c` / `C` / `r` / `d` | 현재 탭 `tcd`만 변경 / 워크스페이스 경로 이전(Relocate) / 이름 변경 / 삭제 |
| **Vim/Nvim Processes** | `r` / `<CR>` | 목록 새로고침 / 백그라운드(`[BG]`/`[STOPPED]`) Neovim 세션 현재 창으로 가져오기(Takeover) |

### 창별 버퍼 바 & 창 크기 조절 (`winbuf.nvim` & [`keymaps.lua`](../lua/configs/keymaps.lua))

전역 탭라인(`showtabline = 0`) 대신 각 분할 창 상단 Winbar에 창별 버퍼 목록(`winbuf.nvim`)을 표시합니다.

| 키 | 모드 | 동작 |
| :--- | :---: | :--- |
| `<S-h>` / `<S-l>` | `n` | 현재 창에서 이전 / 다음 버퍼로 순환 |
| `<A-h>` / `<A-j>` / `<A-k>` / `<A-l>` | `n` | 현재 버퍼를 왼쪽 / 아래 / 위 / 오른쪽 분할 창으로 이동 |
| `<leader>bd` / `<leader>bD` | `n` | 현재 창에서 버퍼 닫기 / 현재 분할 창 닫기(고아 버퍼 자동 정리) |
| `<C-Up>` / `<C-Down>` | `n`, `t` | 상하 분할 창의 높이 확대 / 축소 |
| `<C-Right>` / `<C-Left>` | `n`, `t` | 좌우 분할 창의 너비 확대 / 축소 |

---

## 3. 파일 탐색 · 퍼지 검색 · 빠른 이동 (Common)

### 플로팅 파일 탐색기 & 브레이스 일괄 생성 (`mini.files` + Harpoon 사이드 패널)

`<leader>e`로 열며, 현재 워크스페이스에 Harpoon 고정 파일이 있으면 우측에 Harpoon 사이드 패널이 함께 열리고 `<Tab>`으로 두 패널 사이를 오갈 수 있습니다.

| 키 (`mini.files` 내부) | 동작 |
| :--- | :--- |
| `l` / `<CR>`, `h` / `-` | 디렉터리 진입(파일 열기) / 상위 디렉터리 이동 |
| `<C-v>` / `<C-s>` / `<C-t>` | 커서 파일을 수직 분할 / 수평 분할 / 새 탭으로 열기 |
| `=` | 버퍼 편집 내용(생성·이름변경·이동·삭제) 파일시스템 동기화 |
| **`ga`** | **입력창 브레이스 확장 생성 + 자동 동기화** (예: `ft_{atoi,printf,strncpy}.c`, `ex{00..05}/main.c`) |
| **`ge`** | **버퍼에 직접 적은 새 패턴 줄을 제자리 브레이스 확장 + 자동 동기화** |
| `g.` / `_` / `<C-l>` | 숨김 파일 표시 토글 / 현재 `cwd` 열기 / 새로고침 |
| `` ` `` / `~` | 현재 커서 폴더로 전역 `cd` / 현재 탭 `tcd` 변경 |
| `<Tab>` / `q` / `<Esc>` | 우측 Harpoon 패널로 포커스 전환 / 탐색기 닫기 |

### 퍼지 검색 (`telescope.nvim`)

| 키 | 동작 |
| :--- | :--- |
| `<leader>ff` / `<leader>fg` | 프로젝트 파일 검색 (`find_files`) / 실시간 문자열 검색 (`live_grep`) |
| `<leader>fb` / `<leader>fr` | 열린 버퍼 검색 (`<C-d>` 또는 노멀 `dd`로 버퍼 닫기) / 최근 파일 검색 (`oldfiles`) |
| `<leader>fs` / `<leader>fS` | 현재 파일 LSP 심볼 검색 / 워크스페이스 전체 LSP 심볼 검색 |
| `<leader>fm` / `<leader>fj` | Vim 마크(`marks`) 검색 / 점프 리스트(`jumplist`) 검색 |
| `<leader>ft` | 프로젝트 내 `TODO` / `FIXME` / `NOTE` 주석 검색 (`TodoTelescope`) |
| `<leader>fh` / `<leader>fc` (`<leader>:`) | Neovim 도움말 검색 / 명령어 팔레트 검색 |

### 화면 점프 · 핀 · 마크 · 히스토리 (`flash` · `harpoon` · `marks` · `portal`)

| 분류 | 키 | 모드 | 동작 |
| :--- | :--- | :---: | :--- |
| **Flash** | `s` *(기본)* / `S` | `n`, `x`, `o` | 검색 라벨 점프 / 커서 주변 Treesitter 구문 노드 라벨 선택 |
| | `r` / `R` | `o` / `o`, `x` | 원격(Remote) 조작 후 커서 복귀 / 검색어 위치 Treesitter 범위 선택 |
| | `<C-s>` | `c` | 일반 `/` 검색 중 Flash 라벨 점프 토글 |
| **Treesitter Context** | `[x` | `n` | 상단 고정 컨텍스트 기준 상위 스코프 선언 줄로 점프 |
| **Harpoon (v2)** | `<leader>ha` / `<leader>hh` | `n` | 현재 파일을 워크스페이스(`tcd`) 핀 목록에 추가 / 핀 목록 편집 창 토글 |
| | `<leader>hp` / `<leader>hn` | `n` | 이전 / 다음 Harpoon 고정 파일로 순환 (번호 선택은 `<leader>e` 우측 패널 `1`~`9`) |
| **Portal** | `<leader>jo` / `<leader>ji` | `n` | Jumplist 이전 / 다음 위치를 미니 미리보기 창으로 보며 점프 |
| | `<leader>jO` / `<leader>jI` | `n` | Changelist 이전 / 다음 수정 위치 미리보기 점프 |
| **Marks** | `m{a-zA-Z}`, `dm{x}`, `m]` / `m[` | `n` | `marks.nvim` 좌측 사인 컬럼 마크 표시, 삭제, 다음/이전 마크 순회 |

---

## 4. LSP · 자동완성 · 진단 패널 (Common)

### 자동완성 (`blink.cmp` + `friendly-snippets` + `lazydev.nvim`)

| 키 (Insert 모드) | 동작 |
| :--- | :--- |
| `<Tab>` / `<S-Tab>` (`<C-n>` / `<C-p>`) | 다음 / 이전 자동완성 항목 선택 또는 스니펫 자리표시자 이동 |
| `<CR>` / `<C-e>` | 선택한 항목 확정 / 자동완성 닫기 |
| `<C-Space>` / `<C-k>` | 자동완성 메뉴·상세 문서 수동 토글 / 함수 시그니처 도움말 토글 |

### LSP 탐색 & 리팩터링 ([`lua/plugins/common/lsp.lua`](../lua/plugins/common/lsp.lua))

> **모드별 차이 주의**: 현재 줄 진단 플로팅 팝업은 편집 모드([`42`](./Mode/42.md), [`cpp`](./Mode/cpp.md))에서는 **`<leader>d`** 이지만, 디버그 모드([`42_debug`](./Mode/42_debug.md), [`cpp_debug`](./Mode/cpp_debug.md))에서는 `<leader>d*`가 DAP 단축키 그룹이므로 **`<leader>dd`** 로 동작합니다.

| 키 | 동작 |
| :--- | :--- |
| `gd` / `gD` / `gr` / `K` | 정의 이동 / 선언 이동 / 참조 목록 / 호버 문서 팝업 |
| `<leader>rn` / `<leader>ca` | 심볼 이름 일괄 변경(Rename) / 코드 액션(`telescope-ui-select`) |
| **`<leader>d`** (`edit`) / **`<leader>dd`** (`debug`) | 현재 줄 진단(LSP + Norminette 통합) 플로팅 팝업 |
| `]d` / `[d` | 다음 / 이전 진단 위치로 점프 (자동 팝업 표시) |
| `<leader>th` | LSP Inlay Hints 표시 토글 |
| `<leader>ch` | `clangd` 소스 ↔ 헤더 파일 즉시 전환 (`42*`: C 전용, `cpp*`: C/C++) |
| `<leader>cA` / `<leader>ci` / `<leader>cth` | `clangd` AST 트리 보기 / 심볼 정보 / 타입 계층 구조(Type Hierarchy) |

### 에러 · 심볼 · TODO 패널 (`trouble.nvim` & `todo-comments.nvim`)

| 키 | 동작 |
| :--- | :--- |
| `<leader>xx` / `<leader>xX` | 워크스페이스 전체 진단 패널 / 현재 버퍼 진단 패널 토글 |
| `<leader>xs` / `<leader>xr` | 현재 파일 심볼 아웃라인 트리 / 커서 심볼의 LSP 정의·참조·구현 우측 창 |
| `<leader>xQ` / `<leader>xL` | Quickfix 목록 / Location 목록 Trouble 패널 토글 |
| `[q` / `]q` | 이전 / 다음 Trouble 항목(닫혀 있으면 Quickfix 항목)으로 점프 |
| `]t` / `[t`, `<leader>xt` / `<leader>xT` | 다음·이전 TODO 주석 점프, 전체 TODO 패널 / 핵심(`TODO`,`FIX`,`FIXME`) 패널 |

---

## 5. Git · 터미널 · 전역 UI 토글 (Common)

### Git (`gitsigns.nvim` · `diffview.nvim` · `lazygit.nvim`)

| 키 | 동작 |
| :--- | :--- |
| `<leader>lg` | **LazyGit** 플로팅 TUI 열기 |
| `<leader>gdo` / `<leader>gdc` | **Diffview** 전체 변경사항 비교 열기 / 닫기 (3-way merge 지원) |
| `<leader>gdf` / `<leader>gdh` | 현재 파일 커밋 히스토리 / 프로젝트 전체 커밋 히스토리 (`DiffviewFileHistory`) |
| `]h` / `[h` (`]H` / `[H`) | 다음 / 이전 (마지막 / 첫 번째) Git Hunk 이동 |
| `<leader>ghs` / `<leader>ghr` / `<leader>ghu` | 현재 Hunk(또는 선택 줄) 스테이징 / 되돌리기(Reset) / 스테이징 취소 |
| `<leader>ghS` / `<leader>ghR` | 현재 파일 전체 스테이징 / 현재 파일 전체 초기화 |
| `<leader>ghp` / `<leader>ghb` | Hunk 변경사항 인라인 미리보기 / 현재 줄 전체 Blame 팝업 |
| `<leader>ghd` / `<leader>ghD` | 인덱스 대비 Diff / 직전 커밋(`~`) 대비 Diff 분할 보기 |
| `ih` (`o`, `x` 모드) | Git Hunk 텍스트 오브젝트 (예: `vih`, `dih`) |

### 터미널 및 전역 토글 (`<leader>t*` / `<leader>wt*`)

| 키 | 모드 | 동작 |
| :--- | :---: | :--- |
| `<leader>tt` | `n`, `t` | 현재 작업 경로(`pwd`)로 `cd`한 **플로팅 터미널** 열기/닫기 토글 (`<Esc>` 또는 노멀 `q`로 숨김) |
| `<leader>tT` | `n`, `t` | 파일시스템 루트(`/`)로 `cd`한 **플로팅 터미널** 열기/닫기 토글 |
| `<leader>wtv` / `<leader>wts` | `n` | 현재 `pwd` 기준 **수직 / 수평 분할 터미널** 새로 열기 (내부 `<Esc>`로 터미널 노멀 모드 전환) |
| `<leader>tl` | `n` | 탭(`» `)·줄 끝 공백(`·`) 시각화(`list`) 토글 (`42*` C/Makefile에서는 기본 켜짐) |
| `<leader>tb` / `<leader>tw` | `n` | Git 현재 줄 인라인 Blame 토글 / 단어 단위 Diff 강조 토글 |
| `<leader>tc` / `<leader>tC` | `n` | 상단 고정 컨텍스트(`treesitter-context`) 표시 토글 / 기준(`cursor` ↔ `topline`) 전환 |
| `<leader>tm` | `n` | Markdown 인라인 렌더링(`render-markdown.nvim`) 토글 |
