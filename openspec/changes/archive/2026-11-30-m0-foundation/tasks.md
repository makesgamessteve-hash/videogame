# Tasks

## 1. Build system
- [x] 1.1 Root CMakeLists with engine library, executable, tests, coverage option; SDL3 FetchContent; vendored Lua
- [x] 1.2 CMakePresets for linux/windows/macos/web/coverage; data/ copied beside the binary; web data package

## 2. Engine
- [x] 2.1 Platform glue: SDL window, GL context, main loop (desktop + emscripten), headless mode
- [x] 2.2 Core: log, VFS with mods overlay, fixed-timestep loop
- [x] 2.3 Renderer: shader prelude, low-res target + letterboxed upscale, lit mesh drawing
- [x] 2.4 Lua host with `bs` API; `data/core/scripts/main.lua` spinning cube

## 3. Quality
- [x] 3.1 C unit tests (utest) incl. offscreen GL renderer tests
- [x] 3.2 In-engine Lua test runner + exact Lua line coverage + threshold script
- [x] 3.3 tools/check.sh (build, tests, coverage gates, openspec validate)

## 4. Delivery & hygiene
- [x] 4.1 GitHub Actions CI (Linux gcc/clang + coverage, Windows, macOS, web) and Pages deploy
- [x] 4.2 README with Pages link on top, LICENSE-ASSETS.md, THIRD_PARTY_NOTICES.md
- [x] 4.3 AGENTS.md (project rules + ponytail rules), CLAUDE.md, .claude/settings.json enabling ponytail
