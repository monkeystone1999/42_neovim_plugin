# Hidden Keymaps (`which-key` 제외 단축키 목록)

[`lua/plugins/common/which-key.lua`](../lua/plugins/common/which-key.lua)의 `filter` 설정에 따라 `desc` 메타데이터가 생략되어 `which-key` 팝업에 노출되지 않는 전역 단축키와, 특정 플로팅 패널/창 내부에서만 동작하는 버퍼 로컬 단축키 목록입니다.

---

## 1. 파일 및 심볼 검색 — Telescope ([`lua/plugins/common/telescope.lua`](../lua/plugins/common/telescope.lua))

*(전 모드 공통, `desc` 미지정으로 `which-key` 팝업에서 숨김 처리됨)*

| 단축키 | 모드 | 동작 |
| :--- | :---: | :--- |
| `<leader>ff` | `n` | 프로젝트 파일 검색 (`find_files`) |
| `<leader>fg` | `n` | 프로젝트 내 텍스트 검색 (`live_grep`) |
| `<leader>fb` | `n` | 열린 버퍼 목록 검색 (`buffers` — 내부 `<C-d>` / 노멀 `dd`로 버퍼 삭제) |
| `<leader>fh` | `n` | Neovim 도움말 태그 검색 (`help_tags`) |
| `<leader>fr` | `n` | 최근 열었던 파일 검색 (`oldfiles`) |
| `<leader>fc` / `<leader>:` | `n` | 명령어 팔레트 검색 (`commands`) |
| `<leader>fs` | `n` | 현재 파일 LSP 심볼 검색 (`lsp_document_symbols`) |
| `<leader>fS` | `n` | 워크스페이스 전체 LSP 심볼 검색 (`lsp_workspace_symbols`) |
| `<leader>fm` | `n` | Vim 마크 목록 검색 (`marks`) |
| `<leader>fj` | `n` | 점프 리스트 검색 (`jumplist`) |

> 참고: `<leader>ft` (`TodoTelescope`)는 [`trouble.lua`](../lua/plugins/common/trouble.lua)에 `desc`가 등록되어 있어 `which-key`에 표시됩니다.

---

## 2. 탐색기 · 플로팅 터미널 · 대시보드 · 기본 안전 매핑 (전 모드 공통)

| 단축키 | 모드 | 동작 | 정의 파일 |
| :--- | :---: | :--- | :--- |
| `<leader>e` | `n` | `mini.files` 플로팅 탐색기(+ 우측 Harpoon 사이드 패널) 토글 | [`lua/plugins/common/mini_files.lua`](../lua/plugins/common/mini_files.lua) |
| `<leader>tt` | `n`, `t` | 현재 `:pwd`로 `cd` 후 플로팅 터미널 열기/닫기 | [`lua/configs/keymaps.lua`](../lua/configs/keymaps.lua) |
| `<leader>tT` | `n`, `t` | 루트(`/`) 디렉터리로 `cd` 후 플로팅 터미널 열기/닫기 | [`lua/configs/keymaps.lua`](../lua/configs/keymaps.lua) |
| `<leader>db` | `n` | 반응형 대시보드 토글 | [`lua/custom/dashboard/dashboard.lua`](../lua/custom/dashboard/dashboard.lua) |
| `<leader>ws` | `n` | 플로팅 워크스페이스 목록 창 토글 | [`lua/custom/workspace/workspace_buffer.lua`](../lua/custom/workspace/workspace_buffer.lua) |
| `q:` | `n` | 실수로 열리는 명령줄 히스토리 창 비활성화 (`<Nop>`) | [`lua/configs/options.lua`](../lua/configs/options.lua) |
| `j` / `k` | `n`, `x` (`markdown`) | 자동 줄바꿈된 마크다운에서 시각 줄(`gj`/`gk`) 이동 (숫자 접두사 `5j` 등은 실제 줄 유지) | [`lua/configs/options.lua`](../lua/configs/options.lua) |
| `q` / `<Esc>` | `n` (보조 창) | `help`, `qf`, `ClangdAST`, `ClangdTypeHierarchy`, `notify`, `lspinfo`, `checkhealth`, `man` 즉시 닫기 | [`lua/configs/keymaps.lua`](../lua/configs/keymaps.lua) |

---

## 3. 패널 · 보조 창 전용 로컬 키맵

### `mini.files` & Harpoon 사이드 패널 ([`lua/plugins/common/mini_files.lua`](../lua/plugins/common/mini_files.lua))

| 단축키 | 대상 창 | 동작 |
| :--- | :--- | :--- |
| `l` / `<CR>`, `h` / `-` | `mini.files` | 디렉터리 진입·파일 열기 / 상위 디렉터리 이동 |
| 새 줄 입력 (`InsertLeave`) | `mini.files` | 기본 zsh 브레이스 확장 일괄 생성 및 즉시 자동 `synchronize` |
| `=` / `:w` | `mini.files` | 버퍼 편집 사항 zsh 브레이스 확장 및 파일시스템 반영 (`synchronize`) |
| `<C-v>` / `<C-s>` / `<C-t>` | `mini.files` | 수직 분할 / 수평 분할 / 새 탭으로 열기 |
| `g.` / `_` / `<C-l>` / `` ` `` / `~` | `mini.files` | 숨김 토글 / `cwd` 열기 / 새로고침 / `cd` / `tcd` |
| `<Tab>` | `mini.files` ↔ Harpoon 패널 | 두 플로팅 패널 간 포커스 양방향 전환 |
| `1`~`9`, `<CR>`, `<C-v>`, `<C-s>`, `dd` | Harpoon 사이드 패널 | 번호·현재 줄 파일 열기(분할 열기), 핀 항목 삭제 |
| `q` / `<Esc>` | `mini.files` / Harpoon 패널 | 미반영 편집 사항 자동 동기화 후 탐색기와 Harpoon 패널 함께 닫기 |

### 워크스페이스 목록 & 대시보드 ([`workspace_buffer.lua`](../lua/custom/workspace/workspace_buffer.lua), [`dashboard/`](../lua/custom/dashboard))

| 단축키 | 대상 창 | 동작 |
| :--- | :--- | :--- |
| `<CR>` / `s` / `a` | Workspace 목록 / 패널 | 워크스페이스 로드 / 현재 세션 저장 / 새 경로 등록 |
| `c` / `C` / `r` / `d` | Workspace 목록 / 패널 | 현재 탭 `tcd` 변경 / 등록 경로 이전(Relocate) / 이름 변경 / 삭제 |
| `e` / `f` / `g` / `q` | Dashboard Project 패널 | 탐색기(`mini.files`) / 파일 검색 / Grep / 전체 종료(`confirm qa`) |
| `t` / `<BS>` | Dashboard | Half 모드 우측 패널 전환 / 서브 뷰 복귀 |
| `r` / `<CR>` | Dashboard Vim Processes | 프로세스 새로고침 / 백그라운드 Neovim 세션 Takeover |

### 모드 전용 보조 창 닫기 키맵

| 활성 모드 | 대상 창 | 단축키 | 동작 | 정의 파일 |
| :--- | :--- | :---: | :--- | :--- |
| `42_debug`, `cpp_debug` | `dapui_*`, `dap-repl` | `q` / `<Esc>` | 분할된 모든 DAP UI 창을 한 번에 닫기 | [`lua/plugins/roles/debug/dap.lua`](../lua/plugins/roles/debug/dap.lua) |
| `42_debug` | 하단 Runner 터미널 | `q` / `<Esc>` (노멀) | 실행 / Valgrind / 테스트 / ReleaseCheck 결과 창 닫기 | [`lua/custom/runner.lua`](../lua/custom/runner.lua) |
| `cpp_debug` | Overseer 태스크 목록 | `q` / `<Esc>` | Overseer 빌드 패널 닫기 | [`lua/plugins/modes/cpp_debug/cmake.lua`](../lua/plugins/modes/cpp_debug/cmake.lua) |
| `42` | 내장 PDF 뷰어 | `q` (`j/k/+/-/t/gp/o`) | PDF 뷰어 닫기 및 `/tmp` 렌더링 캐시 정리 | [`lua/custom/pdfviewer.lua`](../lua/custom/pdfviewer.lua) |
