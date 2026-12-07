# `cpp_debug` Mode — C/C++ Debug / Build / Test / Release 가이드 (`:Mode cpp_debug`)

- **영역 / 역할**: `family = "cpp"`, `role = "debug"` (`lua/plugins/modes/cpp_debug/` + `lua/plugins/roles/debug/`)
- **상태바 표시**: `󰃤 CPP:DBG` (`#2ac3de`) + 중앙 CMake 상태(`󰔷 <BuildType/Preset> [<BuildTarget> ▶ <LaunchTarget>]`)
- **핵심 의도**: C/C++ 프로젝트의 **CMake(Ninja 병렬 빌드), Overseer 태스크 로그 관리, CTest 단위 테스트, `codelldb` DAP 디버깅, 멀티 빌드 디렉터리 `compile_commands.json` 자동 동기화**에 집중하는 모드입니다. 편집 보조·자동 포매터(`conform`, `neogen`, `obsidian`, `autopairs` 등)를 언로드(`cond = false`)해 빌드·디버깅 중 키맵 충돌과 불필요한 리소스를 없앱니다.

---

## 1. 활용 워크플로우

1. **진입**: [`cpp`](./cpp.md) 편집 모드에서 **`<leader>md`** (`:ModeToggle`)를 눌러 작업 중인 버퍼와 창 분할을 유지한 채 `cpp_debug`로 즉시 전환합니다.
2. **CMake 구성 & `compile_commands.json` 자동 연동**:
   - `<leader>cg` (`CMakeGenerate`)로 `-G Ninja -DCMAKE_EXPORT_COMPILE_COMMANDS=1` 구성을 실행합니다 (`CMakeLists.txt` 저장 시 자동 재구성 활성).
   - 플로팅 터미널(`<leader>tt`) 등에서 `cmake -B build/release_x86`처럼 임의의 하위 폴더(depth 1~3)에 직접 빌드했더라도, 터미널을 닫거나(`TermClose`) 창 포커스가 돌아오거나(`FocusGained`) 워크스페이스(`DirChanged`)가 바뀔 때 **수정 시각(`mtime`)이 가장 최신인 `compile_commands.json`을 자동으로 프로젝트 루트에 심볼릭 링크(Linux)/복사(Windows)** 하고 실행 중인 `clangd`에 재시작 없이 즉시 반영(`workspace/didChangeWatchedFiles`)합니다.
   - 여러 빌드 프로필(`Debug`, `Release`, `asan` 등) 중 특정 `compile_commands.json`을 직접 고르고 싶을 때는 `<leader>cs`를 사용합니다.
3. **병렬 빌드 · 실행 · CTest**:
   - `<leader>cy`(빌드 타입), `<leader>ct`(빌드 타겟), `<leader>cl`(실행/디버그 타겟)을 선택하면 하단 상태바(`lualine`)에 즉시 반영됩니다.
   - `<leader>cb` 빌드는 하단 **Overseer** 패널에 비동기로 출력되고, `<leader>cr` 실행은 표준 입력(`std::cin` / `scanf`)이 가능한 하단 분할 터미널에서 열립니다.
   - CLI 인자나 환경변수가 필요하면 `<leader>cL`(`CMakeTargetSettings`), 단위 테스트는 `<leader>cT`(`CMakeRunTest`)로 실행합니다.
4. **DAP 디버깅 (`codelldb`)**:
   - `<leader>bp`로 중단점을 찍은 뒤 **`<leader>cd`** (`CMakeDebug`) 또는 현재 파일 기준 **`<leader>cD`** (`CMakeDebugCurrentFile`)를 누르면 선택한 CMake 타겟을 `codelldb`로 바로 디버깅합니다.
   - CMake가 아닌 단일 바이너리 프로젝트에서도 **`<F5>`** (`<leader>dc`)를 누르면 디렉터리 내 최신 실행 바이너리(ELF/Mach-O)를 자동 탐색해 디버깅하거나 실행 중인 프로세스(PID)에 Attach할 수 있습니다.
   - 수정할 지점을 찾으면 **`<leader>md`** 로 [`cpp`](./cpp.md) 편집 모드로 돌아갑니다.

---

## 2. 로드되는 전용 플러그인

### ① `cpp_debug` 모드 고유 (`modes/cpp_debug/`)
| 플러그인 | 파일 | 역할 |
| :--- | :--- | :--- |
| `stevearc/overseer.nvim` | [`lua/plugins/modes/cpp_debug/cmake.lua`](../../lua/plugins/modes/cpp_debug/cmake.lua) | CMake 빌드 로그 및 백그라운드 태스크를 관리하는 하단 패널 (`q`/`<Esc>` 닫기) |
| `Civitasv/cmake-tools.nvim` | [`lua/plugins/modes/cpp_debug/cmake.lua`](../../lua/plugins/modes/cpp_debug/cmake.lua) | Ninja 병렬 빌드, 빌드 타입/타겟/프리셋/인자 관리, CTest 실행, `codelldb` 디버그 런처, 최신 `compile_commands.json` 루트 동기화 |

### ② Debug 역할 공유 (`roles/debug/` — `42_debug` + `cpp_debug` 공유)
| 플러그인 | 파일 | 역할 |
| :--- | :--- | :--- |
| `mfussenegger/nvim-dap`<br>`rcarriga/nvim-dap-ui`<br>`nvim-neotest/nvim-nio`<br>`theHamsta/nvim-dap-virtual-text`<br>`jay-babu/mason-nvim-dap.nvim` | [`lua/plugins/roles/debug/dap.lua`](../../lua/plugins/roles/debug/dap.lua) | `codelldb` 자동 설치, CMake DAP 연동 및 독립 바이너리/PID Attach 런처, 디버거 UI 레이아웃 및 코드 옆 실시간 변수 값 표시 |

---

## 3. 고유 단축키 및 명령어

### CMake & Overseer 빌드 · 실행 · 테스트 ([`cmake.lua`](../../lua/plugins/modes/cpp_debug/cmake.lua))

| 키 | 명령어 | 동작 |
| :--- | :--- | :--- |
| `<leader>cg` | `:CMakeGenerate` | Ninja 기반 CMake 구성 및 `compile_commands.json` 생성·루트 연결 |
| `<leader>cb` | `:CMakeBuild` | 멀티코어 병렬 빌드(`--parallel`) 실행 (하단 Overseer 패널 자동 표시) |
| `<leader>cc` | `:CMakeClean` | CMake 빌드 산출물 클린 |
| `<leader>cr` | `:CMakeRun` | 선택한 Launch 타겟을 입력 가능한 하단 터미널에서 실행 |
| `<leader>cd` | `:CMakeDebug` | 선택한 Launch 타겟을 `codelldb`(`nvim-dap`)로 빌드 후 디버깅 시작 |
| `<leader>cy` | `:CMakeSelectBuildType` | 빌드 타입 선택 (`Debug`, `Release`, `RelWithDebInfo` 등) |
| `<leader>ct` | `:CMakeSelectBuildTarget` | 컴파일할 빌드 타겟 선택 |
| `<leader>cl` | `:CMakeSelectLaunchTarget` | 실행 및 디버깅 대상 타겟 선택 |
| `<leader>cL` | `:CMakeTargetSettings` | 실행 타겟의 커맨드라인 인자(`args`) 및 환경변수(`env`) 설정 |
| `<leader>cT` | `:CMakeRunTest` | **CTest** 단위 테스트 목록(라벨 포함)에서 선택 실행 |
| `<leader>cR` | `:CMakeRunCurrentFile` | 현재 열려 있는 소스 파일이 속한 타겟 즉시 실행 |
| `<leader>cD` | `:CMakeDebugCurrentFile` | 현재 열려 있는 소스 파일이 속한 타겟 즉시 DAP 디버깅 |
| `<leader>cx` | `:CMakeStopExecutor` + `:CMakeStopRunner` | 진행 중인 CMake 빌드 및 실행 작업 강제 중지 |
| `<leader>cs` | `:CMakeSelectCompileCommands` | 하위 빌드 폴더들의 `compile_commands.json` 후보 목록(최신순)에서 직접 선택해 루트에 연결 |
| `<leader>cS` | `:CMakeSyncCompileCommands` | 가장 최근(`mtime` 1위) `compile_commands.json`을 루트에 강제 동기화 및 `clangd` 갱신 |
| `<leader>ot` / `<leader>or` | `:OverseerToggle` / `:OverseerRun` | 하단 Overseer 태스크 목록 창 토글 / 태스크 선택 실행 |
| - | `:CMakeSelectConfigurePreset` / `:CMakeSelectBuildPreset` | `CMakePresets.json` 사용 프로젝트에서 Configure / Build 프리셋 선택 |

### DAP 디버거 제어 (`42_debug` & `cpp_debug` 공유 — [`dap.lua`](../../lua/plugins/roles/debug/dap.lua))

| 키 | 대체 키 | 모드 | 동작 |
| :--- | :--- | :---: | :--- |
| `<leader>bp` | - | `n` | 현재 줄 일반 중단점(`●`) 토글 (`winbuf`의 `<leader>bd`/`bD`와 충돌 없음) |
| `<leader>bP` | - | `n` | 조건부 중단점(`◆`) 설정 |
| `<leader>bl` | - | `n` | 로그포인트(`◈`) 설정 |
| `<F5>` | `<leader>dc` | `n` | 디버깅 시작(비-CMake 단독 실행/Attach 또는 진행 중인 CMake 디버그 재개) / `Continue` |
| `<F10>` | `<leader>do` | `n` | 다음 줄로 이동 (`Step Over`) |
| `<F11>` | `<leader>di` | `n` | 함수 내부로 진입 (`Step Into`) |
| `<F12>` | `<leader>dO` | `n` | 현재 함수 밖으로 나오기 (`Step Out`) |
| `<leader>dr` | - | `n` | 직전 디버그 세션 다시 실행 (`run_last`) |
| `<leader>de` | - | `n`, `v` | 커서/선택 영역 표현식 평가 (`Eval`) |
| `<leader>du` / `<leader>dt` | - | `n` | DAP UI 창 수동 토글 / 디버깅 강제 종료 (`Terminate`) |
| `q` / `<Esc>` | - | DAP UI 창 | DAP 보조 분할 창 어디서든 전체 DAP UI 레이아웃 한 번에 닫기 |

---

## 4. Common 모듈 내 모드별 동작·키맵 차이점

| 공통 / 비교 대상 | 항목 | `cpp_debug` 모드 동작 | 다른 모드와의 차이 |
| :--- | :--- | :--- | :--- |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **줄 진단 팝업 키맵** | **`<leader>dd`** | 편집 모드(`cpp`, `42`)에서는 **`<leader>d`** 사용 (`*_debug`에서는 `<leader>d*`가 DAP 접두사이므로 분리) |
| [`lsp.lua`](../../lua/plugins/common/lsp.lua) | **LSP 구성** | `cpp` 편집 모드와 동일 (`clangd` C/C++ `iwyu`/`llvm` + `neocmake`, `<leader>ch`/`cA`/`ci`/`cth` `(C/C++)`) | `42` / `42_debug`는 `clangd` C 전용(`-xc`, 헤더 자동 삽입 차단) + `ruff` + `basedpyright` |
| [`options.lua`](../../lua/configs/options.lua) | **`.h` & 들여쓰기** | `.h` C 강제 없음, C/C++ 공백 2칸(`expandtab=true`), `list` 기본 비활성 | `42` / `42_debug`는 `.h` C 강제 + 하드 탭 4칸 + `list=true` |
| [`which-key.lua`](../../lua/plugins/common/which-key.lua) | **리더 그룹 구성** | **4개 모드 중 유일하게 `<leader>o` (`Overseer`) 활성** + `<leader>d` (`Debug (DAP) / Diagnostics`), `<leader>b`=`Buffer / Breakpoint`, `<leader>c`=`Build / Test / CMake / Code` | `cpp`의 `<leader>n`(`Neogen`)과 `<leader>s`(`Search/Replace`)는 비활성화됨 |
| [`lualine.lua`](../../lua/custom/bases/lualine.lua) | **상태바 표시** | `󰃤 CPP:DBG` (`#2ac3de`) 뱃지 + **4개 모드 중 유일하게 중앙에 CMake 빌드 타입/프리셋 및 `[빌드타겟 ▶ 실행타겟]` 실시간 표시** | `cpp`, `42`, `42_debug`에서는 CMake 상태바 컴포넌트 비활성 |
| [`workspace.lua`](../../lua/custom/bases/workspace.lua) | **Obsidian 동기화** | `:WorkspaceInitDocs` 및 자동 `docs/` 생성 비활성 (문서 초기화는 [`cpp`](./cpp.md) 편집 모드 전담) | [`cpp`](./cpp.md) 모드에서만 활성화됨 |
| **`<leader>c*` 비교** | **동일 키 다른 동작** | `<leader>cc`=`CMakeClean`<br>`<leader>cr`=`CMakeRun`<br>`<leader>ct`=`CMakeSelectBuildTarget`<br>`<leader>cR`=`CMakeRunCurrentFile` | [`42_debug`](./42_debug.md)에서는 같은 키가 각각 `make clean`, 바이너리 직접 실행, 테스트 명령 실행, 42 제출 일괄 검증으로 동작 |
