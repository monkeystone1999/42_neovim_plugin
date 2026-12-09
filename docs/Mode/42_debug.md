# `42_debug` Mode — 42 Debug / Build / Test / Release 가이드 (`:Mode 42_debug`)

- **영역 / 역할**: `family = "42"`, `role = "debug"` (`lua/plugins/roles/debug/` + `custom.runner` + `custom.norminette`)
- **상태바 표시**: `󰃤 42:DBG` (`#f7768e`)
- **핵심 의도**: 42 과제(C / Python)의 **Makefile 빌드, 실행, `codelldb` 단계별 디버깅, `Valgrind` 메모리·FD 누수 검사, 제출 직전 릴리즈 일괄 점검**에 특화된 모드입니다. 자동 포매터(`conform.nvim`)나 편집 보조 플러그인(`autopairs`, `surround`, `grug-far`, `undotree`, `42-header`)을 언로드(`cond = false`)하여, 검증·디버깅 도중 의도치 않은 자동 포맷이나 키 충돌 없이 테스트에만 집중할 수 있습니다.

---

## 1. 활용 워크플로우

1. **진입**: [`42`](./42.md) 편집 모드에서 **`<leader>md`** (`:ModeToggle`)를 누르면 열려 있던 파일과 창 레이아웃을 그대로 유지한 채 `42_debug`로 전환됩니다.
2. **컴파일 & 에러 추적**:
   - `<leader>cm` (`make`) 또는 `<leader>cM` (`make re`)로 비동기 빌드합니다.
   - 컴파일 에러가 발생하면 자동으로 `Trouble qflist`(또는 Quickfix)가 열리며, `]q` / `[q`로 에러 위치를 순회합니다.
3. **실행 · Valgrind · 테스트**:
   - `<leader>cr`: 프로젝트 내 최신 실행 바이너리(ELF/Mach-O 매직 넘버 자동 탐지)와 인자를 입력받아 하단 분할 터미널에서 실행합니다 (표준 입력 지원, 이전 바이너리·인자 자동 기억).
   - `<leader>cv`: 동일한 바이너리를 `valgrind --leak-check=full --show-leak-kinds=all --track-origins=yes --track-fds=yes` 옵션으로 실행해 메모리 누수와 미종료 파일 디스크립터까지 한 번에 검사합니다.
   - `<leader>ct`: `Makefile`에 `test:` 타겟이 있으면 `make test`, Python 버퍼면 감지된 `.venv`의 `python -m pytest`를 기본 제안하며 입력한 커스텀 테스트 명령어를 디렉터리별로 기억합니다.
   - `<leader>rp`: 현재 열린 Python 파일을 `.venv`(또는 `python3`)로 즉시 실행합니다.
4. **DAP 중단점 디버깅 (`codelldb`)**:
   - Makefile `CFLAGS`에 `-g`(또는 `-g3`)를 넣고 빌드한 뒤, 문제 줄에서 `<leader>bp`로 중단점을 찍고 `<F5>`(`<leader>dc`)를 누릅니다.
   - `Launch executable` / `Launch executable with arguments` / `Attach to process` 중 하나를 고르면 `nvim-dap-ui`와 인라인 변수 값(`virtual-text`)이 자동으로 열립니다.
5. **제출 전 최종 검증**:
   - 디버그용 `-g` 플래그를 제거한 뒤 **`<leader>cR`** (`:ReleaseCheck42`)을 누르면 하단 터미널에서 **`1. norminette` → `2. make fclean && make` → `3. git status --short`** 를 순차 실행해 제출 가능 상태인지 한눈에 검증합니다.
   - 코드 수정이 다시 필요하면 **`<leader>md`** 로 [`42`](./42.md) 편집 모드로 복귀합니다.

---

## 2. 로드되는 전용 플러그인 및 커스텀 모듈

### ① `42_debug` 고유 커스텀 러너 (`init.lua`)
| 구분 | 모듈 | 파일 | 역할 |
| :--- | :--- | :--- | :--- |
| Custom | `custom.runner` (`setup()`) | [`lua/custom/runner.lua`](../../lua/custom/runner.lua) | Makefile 비동기 빌드·클린, 바이너리 실행, Valgrind 누수 검사, 테스트 러너, 42 제출 일괄 검증, Python 실행 |

### ② `42` 도메인 공유 (`42` + `42_debug`)
| 구분 | 모듈 | 파일 | 역할 |
| :--- | :--- | :--- | :--- |
| Custom | `custom.clangd_42` | [`lua/custom/clangd_42.lua`](../../lua/custom/clangd_42.lua) | 저장소 오염 없이 외부 캐시 `compile_commands.json` 자동 생성 및 `clangd` 인덱싱 유지 (`:Clangd42Sync`) |
| Custom | `custom.norminette` | [`lua/custom/norminette.lua`](../../lua/custom/norminette.lua) | 디버깅·수정 중에도 실시간 Norm 위반 여부를 진단으로 확인 |
| Custom | `custom.python_env` | [`lua/custom/python_env.lua`](../../lua/custom/python_env.lua) | `.venv` / `VIRTUAL_ENV` 인터프리터 자동 탐지 (`basedpyright`, `pytest`, `:PythonRun` 연동) |

### ③ Debug 역할 공유 (`roles/debug/` — `42_debug` + `cpp_debug` 공유)
| 플러그인 | 파일 | 역할 |
| :--- | :--- | :--- |
| `mfussenegger/nvim-dap`<br>`rcarriga/nvim-dap-ui`<br>`nvim-neotest/nvim-nio`<br>`theHamsta/nvim-dap-virtual-text`<br>`jay-babu/mason-nvim-dap.nvim` | [`lua/plugins/roles/debug/dap.lua`](../../lua/plugins/roles/debug/dap.lua) | `codelldb` 자동 설치, C/C++ 실행 파일 자동 탐색 런처(직접 실행 / 인자 전달 / PID Attach), 중단점·콜스택·스코프·워치 UI 및 코드 옆 실시간 변수 값 표시 |

---

## 3. 고유 단축키 및 명령어

### 42 빌드 · 실행 · Valgrind · 테스트 · 릴리즈 검증 ([`runner.lua`](../../lua/custom/runner.lua) & [`norminette.lua`](../../lua/custom/norminette.lua))

| 키 | 명령어 | 동작 |
| :--- | :--- | :--- |
| `<leader>cm` | `:MakeBuild` | 상위 경로의 `Makefile` 탐색 후 비동기 `make` 실행 (실패 시 Trouble/Quickfix 자동 포커스) |
| `<leader>cM` | `:MakeBuild re` | 비동기 `make re` 전체 재빌드 |
| `<leader>cc` | `:MakeBuild clean` | 비동기 `make clean` 오브젝트 정리 |
| `<leader>cC` | `:MakeBuild fclean` | 비동기 `make fclean` 산출물 전체 정리 |
| `:MakeBuild <target>` | - | 임의의 Makefile 타겟(예: `:MakeBuild bonus`) 비동기 빌드 |
| `<leader>cr` | `:MakeRun [args]` | 컴파일된 C 실행 파일 자동 탐색 후 하단 분할 터미널에서 실행 (표준 입력 가능) |
| `<leader>cv` | `:MakeValgrind [args]` | 컴파일된 C 실행 파일을 **Valgrind**(`leak-check=full`, `track-origins=yes`, `track-fds=yes`)로 실행 |
| `<leader>ct` | `:MakeTest [cmd]` | 테스트 명령 실행 (`make test` / `.venv pytest` 자동 제안 및 최근 명령 기억) |
| `<leader>cR` | `:ReleaseCheck42` | **42 제출 전 일괄 검증** (`norminette` → `make fclean && make` → `git status --short`) |
| `<leader>rp` | `:PythonRun` | 현재 Python 버퍼 저장 후 감지된 `.venv` 인터프리터로 하단 터미널에서 즉시 실행 |
| - | `:PythonInit42Ruff` | 현재 폴더에 42 기준 `ruff.toml` 템플릿 생성 |
| `<leader>cn` / `<leader>tn` | `:NorminetteRun` / `:NorminetteToggle` | 현재 C 파일 Norminette 수동 검사 / 진단 표시 토글 |

> 하단 러너 터미널 창은 실행 완료 후 노멀 모드에서 **`q`** 또는 **`<Esc>`** 로 즉시 닫을 수 있습니다.

### DAP 디버거 제어 (`42_debug` & `cpp_debug` 공유 — [`dap.lua`](../../lua/plugins/roles/debug/dap.lua))

| 키 | 대체 키 | 모드 | 동작 |
| :--- | :--- | :---: | :--- |
| `<leader>bp` | - | `n` | 현재 줄 일반 중단점(`●`) 토글 (`winbuf`의 `<leader>bd`/`bD`와 충돌 없음) |
| `<leader>bP` | - | `n` | 조건부 중단점(`◆`, 예: `i == 42`) 설정 |
| `<leader>bl` | - | `n` | 실행을 멈추지 않고 메시지를 출력하는 로그포인트(`◈`) 설정 |
| `<F5>` | `<leader>dc` | `n` | 디버깅 시작 / 다음 중단점까지 계속 실행 (`Continue`) |
| `<F10>` | `<leader>do` | `n` | 함수 호출을 건너뛰며 다음 줄 이동 (`Step Over`) |
| `<F11>` | `<leader>di` | `n` | 호출 함수 내부로 진입 (`Step Into`) |
| `<F12>` | `<leader>dO` | `n` | 현재 함수 끝까지 실행 후 호출부로 복귀 (`Step Out`) |
| `<leader>dr` | - | `n` | 직전 디버그 세션 설정 그대로 다시 실행 (`run_last`) |
| `<leader>de` | - | `n`, `v` | 커서 아래 변수 또는 선택 표현식의 현재 값 플로팅 평가 (`Eval`) |
| `<leader>du` | - | `n` | `nvim-dap-ui` 전체 레이아웃 수동 열기 / 닫기 토글 |
| `<leader>dt` | - | `n` | 디버깅 세션 강제 종료 (`Terminate`) |
| `q` / `<Esc>` | - | DAP UI 창 | 어느 DAP 보조 창(`scopes`, `stacks`, `watches`, `repl` 등)에서든 전체 UI 한 번에 닫기 |

---

## 4. Common 모듈 내 모드별 동작·키맵 차이점

| 공통 / 비교 대상 | 항목 | `42_debug` 모드 동작 | 다른 모드와의 차이 |
| :--- | :--- | :--- | :--- |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **줄 진단 팝업 키맵** | **`<leader>dd`** | 편집 모드(`42`, `cpp`)에서는 **`<leader>d`** 사용 (`*_debug`에서는 `<leader>d*`가 DAP 접두사이므로 분리) |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **LSP 구성** | `42` 편집 모드와 동일 (`clangd` C 전용 + 외부 캐시 `compile_commands.json` 자동 연동, `ruff` 79자, `basedpyright` `.venv`) | `cpp` / `cpp_debug`는 C/C++ `clangd`(`iwyu`, `llvm`) + `neocmake` |
| [`options.lua`](../../lua/configs/options.lua) | **`.h` & 들여쓰기** | `c_syntax_for_h = 1`, C 하드 탭 4칸, `list = true`, POSIX EOF 개행 강제 | `cpp` / `cpp_debug`는 C/C++ 스페이스 2칸, `list` 기본 비활성 |
| [`which-key.lua`](../../lua/plugins/common/which-key.lua) | **리더 그룹 구성** | `<leader>b`=`Buffer / Breakpoint`, `<leader>c`=`Build / Test / CMake / Code`, `<leader>d`=`Debug (DAP) / Diagnostics` (`<leader>s` 없음) | `42`/`cpp`는 `<leader>s` 활성·`<leader>d` 그룹 없음, `cpp_debug`는 `<leader>o`(`Overseer`) 추가 |
| [`lualine.lua`](../../lua/custom/bases/lualine.lua) | **상태바 표시** | `󰃤 42:DBG` (`#f7768e`) 뱃지 + C 버퍼 `norminette` 표시 | `42`는 `󰒓 42`, `cpp_debug`는 `󰃤 CPP:DBG` + CMake 타겟 컴포넌트 표시 |
| **`<leader>c*` 비교** | **동일 키 다른 동작** | `<leader>cc`=`make clean`<br>`<leader>cr`=바이너리 실행<br>`<leader>ct`=테스트 명령 실행<br>`<leader>cR`=42 제출 일괄 점검 | [`cpp_debug`](./cpp_debug.md)에서는 같은 키가 각각 `CMakeClean`, `CMakeRun`, `CMakeSelectBuildTarget`, `CMakeRunCurrentFile`로 동작 |
