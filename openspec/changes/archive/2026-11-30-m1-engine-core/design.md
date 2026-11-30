# Design

## Context
M0 engine: SDL main callbacks, fixed 60 Hz loop, Lua host, forward lit renderer into a 480×270 target. Everything platform-specific stays in `src/main.c` / `src/platform/` (coverage-excluded glue).

## Goals / Non-Goals
**Goals:** input, 2D, audio, i18n, saves, point lights, FP controller, scenario tests.
**Non-Goals:** glTF (M2), menus beyond the HUD, physically based lighting (M2), music sequencing (M4).

## Decisions
- **Raw input in C, actions in Lua.** `src/core/input.c` stores key/mouse/gamepad/touch state and edges per fixed step; `scripts/input.lua` owns bindings (data, moddable). SDL events are translated in the glue.
- **Touch mode in Lua** (`scripts/touch.lua`): left-half drag = virtual stick, right-half drag = look, buttons on the right edge. Drawn with the 2D layer.
- **2D layer** shares the low-res target: quads batched per texture, alpha blended, after the 3D pass. Font: font8x8 (public domain) converted to a 128×128 PNG atlas of codepoints 0–255; UTF-8 is decoded and anything above U+00FF becomes `?`.
- **Mixer** (`src/audio/mixer.c`) is pure C rendering float stereo; the glue feeds it from an SDL audio stream callback under the stream lock. Voices: oscillator + linear ADSR; voice stealing picks the oldest.
- **Saves**: C validates names and reads/writes `<pref>/saves/<name>.json`; Lua `scripts/lib/json.lua` encodes/decodes. Web: IDBFS mounted at `/save` before `main`, `FS.syncfs` after each write.
- **Scenario runner**: `--scenario file.lua` loads the file in the game's Lua state; it returns a function run as a coroutine resumed once per frame before updates. Helpers live in `tests/game/lib.lua` so test helpers do not count as game code.
- **Determinism**: headless ticks are exactly one fixed step; no wall-clock reads in game code.

## Testing
C unit tests for input, texture/2D batching, font metrics, mixer (rendered buffers), saves, point-light uniforms (offscreen GL). Lua unit tests for every module. Scenario tests in `tests/game/` run through CTest with Lua coverage.

## Risks / Trade-offs
- Browser audio needs a user gesture; SDL resumes the context on the first input. Accepted.
- font8x8 is 8×8 only; a larger font may come with the KITE OS in M3.
