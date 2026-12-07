# `vim.opt` 인터페이스 및 모드별 옵션 분기

## 값 대입
- `vim.opt.옵션명 = 값` 형태로 대입한다.
- 전역 변수는 `vim.g.*`(예: `mapleader`, `nvim_mode`, `c_syntax_for_h`), 버퍼 로컬 옵션은 `vim.bo[buf].*`, 윈도우 로컬 옵션은 `vim.wo[win].*`를 사용한다.

## 현재 적용된 설정 ([`lua/configs/options.lua`](../lua/configs/options.lua) 및 [`init.lua`](../init.lua))

```lua
-- ==========================================================================
-- 0. 리더 키 및 모드 초기화 (init.lua — lazy.nvim 로드 전 선언)
-- ==========================================================================
local mode = require("custom.mode")
mode.init() -- vim.g.nvim_mode = "42" | "42_debug" | "cpp" | "cpp_debug"

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- ==========================================================================
-- 1. 탭 및 들여쓰기 설정 + 도메인(42 vs cpp) 분기
-- ==========================================================================
vim.opt.tabstop = 4        -- 기본 Tab 표시 폭
vim.opt.shiftwidth = 4     -- >>, << 및 자동 들여쓰기 이동 폭
vim.opt.expandtab = true   -- 기본은 공백(Space) 사용
vim.opt.smarttab = true
vim.opt.autoindent = true
vim.opt.smartindent = true

vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

if mode.is_42() then
    -- [42 / 42_debug] .h 를 C로 인식 + C 파일 42 Norm 하드 탭 4칸·공백 시각화·EOF 개행 강제
    vim.g.c_syntax_for_h = 1
    vim.g.ft42_user = vim.env.USER or "marvin"
    vim.g.ft42_mail = vim.env.MAIL or (vim.g.ft42_user .. "@student.42.fr")
    -- FileType=c : tabstop=4, shiftwidth=4, expandtab=false, list=true, fixendofline=true
else
    -- [cpp / cpp_debug] C/C++ LLVM 기본 스타일과 일치하는 공백 2칸
    -- FileType={c,cpp,objc,objcpp} : tabstop=2, shiftwidth=2, expandtab=true
end
-- FileType=make   : 하드 탭 4칸 (expandtab=false, list=true) — 전 모드 공통
-- FileType=python : 공백 4칸 (expandtab=true) — 전 모드 공통
-- FileType=markdown : 창 로컬 wrap + linebreak + breakindent 자동 적용 및 복원

-- ==========================================================================
-- 2. 화면 및 UI 표시 설정 (UI & Display)
-- ==========================================================================
vim.opt.number = true         -- 좌측에 절대 행(라인) 번호 표시
vim.opt.relativenumber = true -- 현재 커서 기준 상대 행 번호 표시
vim.opt.cursorline = true     -- 커서가 위치한 줄 하이라이트 표시
vim.opt.termguicolors = true  -- 24비트 RGB 트루컬러 지원
vim.opt.signcolumn = "yes"    -- 좌측에 Git(gitsigns) 및 진단/DAP 아이콘 공간 항상 확보
vim.opt.scrolloff = 8         -- 커서 위아래로 최소 8줄 여유 공간 유지
vim.opt.sidescrolloff = 8     -- 가로 스크롤 시 커서 좌우로 최소 8칸 여유 공간 유지
vim.opt.wrap = false          -- 일반 코드 버퍼는 자동 줄바꿈 비활성화
vim.opt.cmdheight = 0         -- 평소 하단 명령줄 숨김 (매크로 녹화 표시는 lualine이 담당)
vim.opt.showmode = false      -- 기본 모드 표시 숨김 (lualine과 중복 방지)
vim.opt.laststatus = 3        -- 분할 창이 여러 개여도 하단 상태바는 전역 1개만 표시
vim.opt.showtabline = 0       -- 상단 전역 탭라인 숨김 (winbuf.nvim + harpoon + workspace 사용)

-- ==========================================================================
-- 3. 검색 및 매칭 설정 (Search & Matching)
-- ==========================================================================
vim.opt.hlsearch = true   -- 검색 매칭된 단어에 하이라이트 유지
vim.opt.incsearch = true  -- 타이핑하는 동안 실시간 매칭 이동
vim.opt.ignorecase = true -- 검색 시 대소문자 무시
vim.opt.smartcase = true  -- 대문자가 포함되면 대소문자 엄격 구분
vim.opt.showmatch = true  -- 닫는 괄호 입력 시 매칭되는 여는 괄호 표시

-- ==========================================================================
-- 4. 시스템 및 성능 설정 (System & Performance)
-- ==========================================================================
vim.opt.clipboard = "unnamedplus" -- 시스템 클립보드와 연동 (WSL에서는 clip.exe / Get-Clipboard 자동 연결)
vim.opt.mouse = "a"               -- 모든 모드에서 마우스 스크롤/클릭 허용
vim.opt.updatetime = 250          -- 이벤트 대기 시간 (ms)
vim.opt.timeoutlen = 1000         -- 복합 단축키(which-key 포함) 다음 입력 대기 시간 (ms)
vim.opt.swapfile = false          -- .swp 파일 비활성화
vim.opt.backup = false            -- 백업 파일 비활성화
vim.opt.undofile = true           -- 종료 후 재실행해도 Undo 히스토리 영구 보존
vim.opt.fileencoding = "utf-8"    -- 기본 파일 저장 인코딩

-- ==========================================================================
-- 5. 창 분할, 자동완성 팝업 및 netrw 비활성화
-- ==========================================================================
vim.opt.splitright = true     -- 수직 분할 시 오른쪽에 새 창 열기
vim.opt.splitbelow = true     -- 수평 분할 시 아래쪽에 새 창 열기
vim.opt.pumheight = 10        -- 기본 팝업 메뉴 최대 높이 10줄
vim.opt.wildmenu = true       -- 명령줄 자동완성 메뉴 활성화
vim.opt.wildoptions = "pum"   -- 명령줄 자동완성을 팝업 메뉴 형태로 표시

-- 구형 netrw 비활성화 (echasnovski/mini.files 로 대체)
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
```
