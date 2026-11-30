# Testing

| Layer | How | Gate |
|---|---|---|
| C unit tests | `tests/c/*.c` with utest.h, run by CTest (`c_unit`) | gcovr ≥95% lines (`gcovr.cfg`) |
| Lua tests | `tests/lua/test_*.lua`, run inside the engine: `bytestorm --headless --test tests/lua` | engine-measured ≥95% lines of `data/**.lua` (`tools/lua_coverage.py`) |
| Game scenarios | `tests/game/scenario_*.lua`, run with `bytestorm --headless --scenario <file>`: a coroutine drives the real game frame by frame (inject input, inspect state, `T.shot()` screenshots into `$BS_SHOTS`) | exit code 0, Lua coverage merged |
| Doc-tests | `tests/lua/test_books.lua`: every code example of every book (EN + DE) compiles, runs 5 frames and fits the page | part of `lua_unit` |
| Fidelity | `tools/fidelity.py`: KITE Python (incl. compiled Blocks samples) is valid CPython; KITE C (carts + book examples) compiles with gcc against `kite.h`; KITE Scheme loads in chibi-scheme | `check.sh` |
| Fuzzing | `tests/fuzz/`: libFuzzer on the Python compiler, assembler, JSON and `.vox` reader | CI job, 60 s each |
| Smoke | `bytestorm --headless --frames 120` on Mesa llvmpipe (SDL offscreen driver) | exit code 0 |
| Web | `tests/web/smoke.mjs`: headless Chromium (desktop + phone emulation) checks the canvas renders | exit code 0 |

## GL in tests

Tests that render create a hidden window on SDL's `offscreen` video driver (EGL + Mesa llvmpipe on
Linux). `BS_REQUIRE_GL=1` (set by `tools/check.sh` and Linux CI) turns a missing context into a
failure; elsewhere those tests are skipped.

## Lua coverage

The engine measures Lua coverage itself (`src/script/lcov.c`): executable lines come from the
compiled function prototypes, so unexecuted functions count as missed. The implicit `return` on a
function's closing `end` is not counted. Output is lcov format.

## Coverage exclusions (platform glue)

| File | Why it is excluded | Covered instead by |
|---|---|---|
| `src/main.c` | SDL entry point, window and GL-context creation | smoke run, web E2E |
| `src/platform/gl.c`, `gl.h` | List of GL function pointers resolved through SDL | every GL test |
