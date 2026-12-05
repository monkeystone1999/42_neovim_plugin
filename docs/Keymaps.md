# Hidden Keymaps (`which-key` 제외 단축키 목록)

`desc`가 제외되어 `which-key` 팝업에 표시되지 않는 단축키 목록입니다.

## LSP 기본 ([lua/plugins/lsp.lua](../lua/plugins/lsp.lua))

| 단축키 | 모드 | 동작 |
| --- | --- | --- |
| `gd` | `n` | 정의로 이동 (Go to definition) |
| `gD` | `n` | 선언으로 이동 (Go to declaration) |
| `K` | `n` | 호버 문서 보기 (Hover documentation) |
| `gr` | `n` | 참조 목록 보기 (Go to references) |
| `<leader>rn` | `n` | 심볼 이름 변경 (Rename symbol) |
| `<leader>ca` | `n` | 코드 액션 (Code action) |
| `<leader>d` | `n` | 현재 줄 진단(에러/경고) 팝업 |

## 파일 및 검색 — Telescope ([lua/plugins/telescope.lua](../lua/plugins/telescope.lua))

| 단축키 | 모드 | 동작 |
| --- | --- | --- |
| `<leader>ff` | `n` | 프로젝트 파일 검색 (Find files) |
| `<leader>fg` | `n` | 프로젝트 내 텍스트 검색 (Live grep) |
| `<leader>fb` | `n` | 열린 버퍼 목록 검색 (Find buffers) |
| `<leader>fh` | `n` | Neovim 도움말 검색 (Help tags) |
| `<leader>fr` | `n` | 최근 연 파일 검색 (Oldfiles) |
| `<leader>fc` | `n` | 명령어 팔레트 검색 (Commands) |
| `<leader>:` | `n` | 명령어 팔레트 검색 (Commands) |
| `<leader>fs` | `n` | 현재 파일 LSP 심볼 검색 (Document symbols) |
| `<leader>fS` | `n` | 워크스페이스 전체 LSP 심볼 검색 (Workspace symbols) |

## 탐색기 — mini.files & Harpoon 사이드 패널 ([lua/plugins/mini_files.lua](../lua/plugins/mini_files.lua))

| 단축키 | 모드 | 동작 |
| --- | --- | --- |
| `<leader>e` | `n` | mini.files 플로팅 탐색기 열기/닫기 (Harpoon 고정 파일이 있으면 우측 패널 동시 표시) |
| `<CR>` / `l` / `h` (`-`) | mini.files | 파일 열기(닫기) / 디렉터리 진입 / 상위 디렉터리 |
| `=` | mini.files | 파일 생성·이름변경·이동·삭제 반영 (Synchronize) |
| `<C-v>` / `<C-s>` / `<C-t>` | mini.files / Harpoon 패널 | 수직 분할 / 수평 분할 / 새 탭으로 열기 |
| `<Tab>` | mini.files / Harpoon 패널 | mini.files 창과 Harpoon 사이드 패널 간 포커스 전환 |

## 터미널 / Git / 대시보드 / 워크스페이스

| 단축키 | 모드 | 동작 | 파일 |
| --- | --- | --- | --- |
| `<leader>tt` | `n`, `t` | 현재 `:pwd`로 `cd` 후 플로팅 터미널 열기/닫기 | [lua/configs/keymaps.lua](../lua/configs/keymaps.lua) |
| `<leader>tT` | `n`, `t` | 루트(`/`) 디렉터리로 `cd` 후 플로팅 터미널 열기/닫기 | [lua/configs/keymaps.lua](../lua/configs/keymaps.lua) |
| `<leader>lg` | `n` | LazyGit 열기 | [lua/plugins/lazygit.lua](../lua/plugins/lazygit.lua) |
| `<leader>db` | `n` | 대시보드 토글 | [lua/custom/dashboard/dashboard.lua](../lua/custom/dashboard/dashboard.lua) |
| `<leader>ws` | `n` | 워크스페이스 목록 열기 | [lua/custom/workspace/workspacelist.lua](../lua/custom/workspace/workspacelist.lua) |
