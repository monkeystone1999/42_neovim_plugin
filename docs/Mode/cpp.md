# `cpp` Mode — C/C++ Editing & Docs 가이드 (`:Mode cpp`)

- **영역 / 역할**: `family = "cpp"`, `role = "edit"` (`lua/plugins/modes/cpp/` + `lua/plugins/roles/edit/`)
- **상태바 표시**: `󰒓 CPP` (`#7aa2f7`) *(구 별칭 `:Mode pro` 및 `NVIM_MODE=pro`도 자동으로 `cpp`로 매핑됩니다)*
- **핵심 의도**: 개인 C / C++ / CMake / Lua 프로젝트에서 42 제약(`norminette`, `42-header`, 하드 탭 4칸 등)을 완전히 걷어내고, **표준 LLVM/IWYU 기반 C/C++ 코드 편집, 리팩터링, Doxygen 주석 자동 생성(`neogen`), 워크스페이스 연동 기술 노트(`obsidian.nvim`) 작성**에 집중하는 모드입니다.

---

## 1. 활용 워크플로우

1. **프로젝트 구조화 및 노트 연동**:
   - 워크스페이스를 등록하거나 `:WorkspaceInitDocs [이름]`을 실행하면 프로젝트 루트에 `README.md`와 `docs/` 폴더가 자동 준비되고 `obsidian.nvim` 볼트로 즉시 연결됩니다.
   - 코드 설계 노트나 API 문서를 `:Obsidian ...` 명령어와 Telescope 피커로 빠르게 오가며 작성하고, `render-markdown.nvim`(`<leader>tm`)으로 깔끔하게 열람합니다.
2. **C/C++ 편집 · 포맷팅 · Doxygen 문서화**:
   - `clangd`가 `--header-insertion=iwyu` 및 `--fallback-style=llvm`으로 동작하며, `<leader>ch`로 `.cpp` ↔ `.h`/`.hpp`를 즉시 오갑니다.
   - C++ 템플릿 인자는 `ci<` / `va<` 텍스트 객체(`mini.ai`)와 `gsr)<`(`mini.surround`)로 손쉽게 편집합니다.
   - 함수·클래스·구조체 작성 후 `<leader>nf` / `<leader>nc` / `<leader>nF`를 누르면 Treesitter가 시그니처·매개변수·반환형을 분석해 Doxygen 주석 스니펫을 생성하며 `<Tab>` / `<S-Tab>`으로 설명만 채우면 됩니다.
   - 저장(`:w`) 시 `clang-format`(C/C++), `gersemi`(CMake), `stylua`(Lua)가 자동 포맷팅을 수행합니다.
3. **CMake 빌드 · CTest · 디버깅 전환**:
   - 컴파일·단위 테스트·디버깅이 필요할 때는 **`<leader>md`** (`:ModeToggle`)를 눌러 열린 버퍼 그대로 [`cpp_debug`](./cpp_debug.md) 모드로 즉시 전환합니다.

---

## 2. 로드되는 전용 플러그인 및 커스텀 연동

비활성 레이어(`roles/debug`, `modes/ft42`, `modes/cpp_debug`)의 플러그인에는 자동으로 `cond = false`가 주입되며, `norminette`/`readme42`/`pdfviewer` 등 42 전용 커스텀 모듈은 아예 초기화되지 않습니다.

### ① `cpp` 모드 고유 (`modes/cpp/` & `workspace.lua` 연동)
| 구분 | 플러그인 / 기능 | 파일 | 역할 |
| :--- | :--- | :--- | :--- |
| Plugin | `danymat/neogen` | [`lua/plugins/modes/cpp/doxygen.lua`](../../lua/plugins/modes/cpp/doxygen.lua) | C / C++ / Lua(`--! @brief`) Doxygen 주석 템플릿 생성 (내장 `vim.snippet` 엔진 사용) |
| Plugin | `obsidian-nvim/obsidian.nvim` | [`lua/plugins/modes/cpp/obsidian.lua`](../../lua/plugins/modes/cpp/obsidian.lua) | 등록된 모든 워크스페이스를 볼트로 자동 등록, `docs/` 하위 노트 관리 및 Telescope 연동 |
| Custom | `workspace` Obsidian 동기화 | [`lua/custom/bases/workspace.lua`](../../lua/custom/bases/workspace.lua) | `cpp` 모드에서만 `:WorkspaceInitDocs` 활성화 및 워크스페이스 추가·변경 시 `README.md` + `docs/` 생성·볼트 실시간 동기화 |

### ② Editing 역할 공유 (`roles/edit/` — `42` + `cpp` 공유)
| 플러그인 | 파일 | 역할 |
| :--- | :--- | :--- |
| `stevearc/conform.nvim` | [`lua/plugins/roles/edit/conform.lua`](../../lua/plugins/roles/edit/conform.lua) | 저장 시 자동 포맷 (`cpp` 모드에서는 `clang-format`, `gersemi`, `stylua` 분기 적용) |
| `echasnovski/mini.surround`<br>`windwp/nvim-autopairs`<br>`chrisgrieser/nvim-recorder` | [`lua/plugins/roles/edit/editing.lua`](../../lua/plugins/roles/edit/editing.lua) | `gs*` 괄호·템플릿(`< >`) 감싸기, 자동 괄호 닫기(`<M-e>`), 슬롯 기반 매크로 녹화 |
| `MagicDuck/grug-far.nvim` | [`lua/plugins/roles/edit/search_replace.lua`](../../lua/plugins/roles/edit/search_replace.lua) | 프로젝트 전역 / 현재 단어 / 현재 파일 검색 및 치환 |
| `nvim-treesitter-textobjects`<br>`echasnovski/mini.ai` | [`lua/plugins/roles/edit/text_obj.lua`](../../lua/plugins/roles/edit/text_obj.lua) | 함수·클래스·인자·템플릿(`< >`) 텍스트 객체 및 구문 이동(`]f`, `]c`, `]a`), 인자 스왑(`<leader>a`) |
| `mbbill/undotree` | [`lua/plugins/roles/edit/undotree.lua`](../../lua/plugins/roles/edit/undotree.lua) | 분기형 Undo 히스토리 트리 시각화 |

---

## 3. 고유 단축키 및 명령어

### Doxygen 문서화 · Obsidian 볼트 · 포맷팅

| 키 / 명령어 | 모드 | 대상 | 동작 |
| :--- | :---: | :--- | :--- |
| `<leader>nf` | `n` | `c`, `cpp`, `lua` | 커서 위치(함수/메서드/클래스) **Doxygen 주석** 생성 (`<Tab>` / `<S-Tab>` 필드 이동) |
| `<leader>nc` | `n` | `c`, `cpp`, `lua` | 클래스 / 구조체(`class`, `struct`) Doxygen 주석 생성 |
| `<leader>nF` | `n` | `c`, `cpp`, `lua` | 파일 상단(`@file`) Doxygen 헤더 주석 생성 |
| `:Neogen [func\|class\|file\|type]` | 명령 | `c`, `cpp`, `lua` | 원하는 대상 타입을 지정해 주석 템플릿 생성 |
| `:WorkspaceInitDocs [이름]` | 명령 | 현재 `tcd` 루트 | 현재 경로에 `README.md` + `docs/` 생성 및 워크스페이스·Obsidian 볼트 즉시 등록 |
| `:Obsidian [subcommand]` | 명령 | `markdown` / 전역 | Obsidian 노트 검색(`quick_switch`), 새 노트(`new` → `docs/` 하위 생성), 백링크(`backlinks`) 등 실행 |
| `<leader>cf` | `n`, `x` | 전체 | 버퍼 / 선택 영역 포맷팅 (`c`/`cpp`: `clang-format`, `cmake`: `gersemi`, `lua`: `stylua`, 폴백: LSP) |
| `<leader>tf` | `n` | 전역 | 저장 시 자동 포맷(Format on Save) 전역 토글 |
| `:FormatDisable[!]` / `:FormatEnable` | 명령 | 전역 / 버퍼 | 자동 포맷 비활성화(`!`는 현재 버퍼만) / 재활성화 |

### Editing 역할 공통 단축키 (`42` & `cpp` 공유, `*_debug`에서는 비활성)

| 분류 | 키 | 모드 | 동작 |
| :--- | :--- | :---: | :--- |
| **Search & Replace** | `<leader>sr` | `n`, `v` | 프로젝트 전역 검색·치환 (`v` 모드에서는 선택 영역으로 검색) |
| (`grug-far.nvim`) | `<leader>sw` / `<leader>sf` | `n` | 현재 커서 단어 검색·치환 / 현재 파일 한정 검색·치환 |
| **Surround** | `gsa` / `gsd` / `gsr` | `n`, `v` | 괄호·따옴표·템플릿 감싸기(`gsaiw>`) / 삭제(`gsd>`) / 교체(`gsr)<`) |
| (`mini.surround`) | `gsf` / `gsF` / `gsh` / `gsn` | `n` | 오른쪽·왼쪽 기호 찾기 / 강조 / 탐색 줄 수 갱신 |
| **Autopairs** | `<M-e>` | `i` | 커서 뒤 표현식을 빠르게 괄호로 감싸기 (`fast_wrap`) |
| **매크로 (`recorder`)** | `q` / `Q` / `<A-q>` | `n` | 매크로 녹화 시작·종료 / 재생 / 슬롯(`a`, `b`, `c`) 전환 |
| | `cq` / `dq` / `yq` / `##` | `n` | 매크로 편집 / 전체 삭제 / 복사 / 매크로 중단점 삽입 |
| **구문 이동·스왑** | `]f` / `[f` (`]F` / `[F`) | `n`, `x`, `o` | 다음·이전 함수/메서드 시작 (끝) 이동 |
| (`text_obj.lua`) | `]c` / `[c`, `]a` / `[a` | `n`, `x`, `o` | 다음·이전 클래스/구조체 시작 이동, 다음·이전 매개변수 이동 |
| | `<leader>a` / `<leader>A` | `n` | 현재 매개변수를 다음 / 이전 매개변수와 즉시 위치 교환 |
| | `af`/`if`, `ac`/`ic`, `aa`/`ia`, `ao`/`io`, `a<`/`i<` | `x`, `o` | 함수, 클래스, 인자, 블록/조건/루프, **C++ 템플릿 `<...>`** 텍스트 객체 (상세: [`TextObjectsMotion.md`](../TextObjectsMotion.md)) |
| **Undo 트리** | `<leader>u` | `n` | Undotree 실행 취소 히스토리 패널 토글 |

---

## 4. Common 모듈 내 모드별 동작·키맵 차이점

| 공통 파일 | 항목 | `cpp` 모드 동작 | 다른 모드와의 차이 |
| :--- | :--- | :--- | :--- |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **줄 진단 팝업 키맵** | **`<leader>d`** | `cpp_debug` / `42_debug`에서는 DAP(`<leader>d*`)와 분리하기 위해 **`<leader>dd`** 사용 |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **`clangd` & 확장 키맵** | `c`, `cpp`, `objc`, `objcpp` 전체 활성, `--header-insertion=iwyu`(미포함 헤더 자동 `#include`), `--fallback-style=llvm`, `completeUnimported=true`, `utf-16` 인코딩, `clangd` 포맷 폴백 허용. `<leader>ch`/`cA`/`ci`/`cth` 설명이 `(C/C++)` | `42` / `42_debug`는 `c`만 허용하고 `--header-insertion=never`, 42 `-xc` 플래그 강제, `clangd` 포맷 비활성 |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **자동 설치 LSP** | `lua_ls`, `clangd`, `neocmake` | `42` / `42_debug`는 `lua_ls`, `clangd`, `ruff`, `basedpyright` (`neocmake` 미포함) |
| [`conform.lua`](../../lua/plugins/roles/edit/conform.lua) | **포매터 & 키 차이** | C/C++ `clang-format`, CMake `gersemi`, Lua `stylua` (`<leader>cf`, `<leader>tf`). **Python 전용 `<leader>cF`는 등록되지 않음** | `42` 모드는 C에 `c_formatter_42`를 강제하고 Python Ruff 자동 수정 키(`<leader>cF`)가 추가됨 |
| [`options.lua`](../../lua/configs/options.lua) | **`.h` 파일타입 & 들여쓰기** | `.h` C 강제 해제(`c_syntax_for_h` 미설정), C/C++ **공백 2칸(`tabstop=2, shiftwidth=2, expandtab=true`)**, `list` 기본 비활성(`<leader>tl`로 수동 토글) | `42` / `42_debug`는 `.h`를 C로 강제하고 하드 탭 4칸(`expandtab=false`) + `list=true` 기본 활성 |
| [`treesitter.lua`](../../lua/plugins/common/treesitter.lua) | **추가 설치 파서** | 공통 파서 + `cpp`, `cmake` | `42` / `42_debug`는 공통 파서 + `python` |
| [`which-key.lua`](../../lua/plugins/common/which-key.lua) | **리더 그룹 구성** | **`<leader>n` (`Doxygen (Neogen)`) 고유 활성** + `<leader>s` (`Search/Replace`), `<leader>b`=`Buffer`, `<leader>c`=`Code / Format` | `<leader>n`은 `cpp` 모드에서만 표시됨 (`cpp_debug`에서도 비활성) |
| [`lualine.lua`](../../lua/custom/bases/lualine.lua) | **상태바 표시** | `󰒓 CPP` (`#7aa2f7`) 뱃지 (Norminette 및 CMake 빌드 타겟 미표시) | `cpp_debug` 전환 시 `󰃤 CPP:DBG` 뱃지와 중앙 CMake 빌드 타겟 상태가 활성화됨 |
| [`workspace.lua`](../../lua/custom/bases/workspace.lua) | **Obsidian 볼트 동기화** | **4개 모드 중 유일하게 활성화** — `:WorkspaceInitDocs` 제공 및 워크스페이스 추가·저장·이전 시 `README.md` + `docs/` 템플릿 자동 준비·Obsidian 실시간 재동기화 | `42`, `42_debug`, `cpp_debug`에서는 비활성화됨 |
