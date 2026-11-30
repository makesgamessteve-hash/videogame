# Proposal

## Why

Byte Storm needs a foundation that every later milestone builds on: one build for Windows, Linux, macOS and the web, a C engine that hands control to Lua scripts in `data/`, and quality gates (≥95% coverage for C and Lua, CI on all platforms, web deploy to GitHub Pages) that are on from the first commit instead of being retrofitted.

## What Changes

- CMake build with presets for desktop, web (emscripten) and coverage; SDL3 fetched at a pinned release; Lua 5.4 and single-header libraries vendored.
- Minimal engine library: platform glue (window, GL context, main loop), GL loader, logging, virtual file system over `data/` (+ `mods/` overlay), Lua host with a small `bs` API, low-resolution renderer (480×270 render target, nearest upscale) drawing a lit, spinning cube that Lua controls.
- Test harness: C unit tests (utest.h + CTest), Lua tests run inside the engine headlessly, precise Lua line coverage measured by the engine itself, gcovr gate for C.
- GitHub Actions: CI on Linux/Windows/macOS/web, coverage gates, Pages deploy from `main` via `actions/deploy-pages`.
- Project hygiene: README with the Pages link on top, CC BY 4.0 asset license, third-party notices, AGENTS.md/CLAUDE.md with ponytail + OpenSpec workflow, ponytail plugin enabled in `.claude/settings.json`.

## Capabilities

### New Capabilities
- `build-and-delivery`: how the game is built, packaged with its external data folder, and delivered on desktop and the web.
- `quality-gates`: the automated checks every commit must pass (tests, coverage thresholds, validation).
- `engine-runtime`: the engine's startup, frame loop, script hand-off and low-resolution presentation.

### Modified Capabilities

## Impact

New repository layout (`src/`, `data/`, `tests/`, `third_party/`, `tools/`, `web/`, `.github/`). Dependencies: SDL3 (zlib), Lua 5.4 (MIT), stb_image (MIT/PD), utest.h (Unlicense).
