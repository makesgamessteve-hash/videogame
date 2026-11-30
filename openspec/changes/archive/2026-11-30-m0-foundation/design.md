# Design

## Context
Empty repository (MIT LICENSE only). Approved plan in `docs/PLAN.md`. Web build is hosted on GitHub Pages, which cannot send COOP/COEP headers, so the web build is single-threaded.

## Goals / Non-Goals

**Goals:** one CMake build for all targets; engine as a static library linked by the game executable and by tests; Lua in control of game logic from day one; coverage gates enforced in CI.

**Non-Goals:** real game content, audio, input mapping beyond quitting, mod manifests (M1).

## Decisions
- **SDL3 via FetchContent, pinned to `release-3.4.20`**, static. Vendoring 30 MB of SDL is not worth it; CI caches the build directory.
- **Own GL loader** (`src/platform/gl.c`): an X-macro list of the GL functions we use, resolved with `SDL_GL_GetProcAddress`. Smaller than glad; on emscripten the GLES3 headers are used directly.
- **Shaders** are written once with no `#version` line; the engine prepends `#version 330 core` or `#version 300 es` + precision.
- **Lua 5.4.9 vendored** (sources only) and compiled into the engine library.
- **Lua coverage measured by the engine** (`src/script/lcov.c`): a line hook records executed lines; executable lines come from walking each loaded chunk's function prototypes (`lineinfo`), so the denominator is exact. Output is lcov `.info`; `tools/lua_coverage.py` enforces 95%.
- **C coverage**: gcc `--coverage` + gcovr `--fail-under-line 95`, excluding `src/platform/*`, `src/main.c` (glue, covered by smoke runs).
- **Headless GL** on CI: SDL3 `offscreen` video driver with EGL on Mesa llvmpipe.
- **Fixed timestep** accumulator in `src/core/loop.c` (pure, unit-tested).
- **Pages** via `actions/upload-pages-artifact` + `actions/deploy-pages`; no `gh-pages` branch.

## Testing
C unit tests for VFS, loop, math, logging, renderer viewport math, shader prelude and (offscreen GL) the renderer itself. Lua tests run with `bytestorm --headless --test tests/lua` inside the engine. A smoke test runs `--headless --frames 120`.

## Risks / Trade-offs
- FetchContent of SDL3 makes the first build slower (~2 min). Accepted.
- Offscreen EGL may be missing on some dev machines; GL tests skip with a message when no context can be created, but CI requires them (env `BS_REQUIRE_GL=1`).
