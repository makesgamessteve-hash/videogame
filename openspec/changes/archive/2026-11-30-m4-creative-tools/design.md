# Design

## Context
M3 gave the KITE OS, carts and the Game Kit. Apps draw into the same 480×270 canvas.

## Goals / Non-Goals
**Goals:** six creative apps, library v1, music in carts. **Non-Goals:** voxel editor and tracker view (M10), undo history, the full v1.0 library size (M10).

## Decisions
- **Apps are plain Lua modules** with `open(cart)`, `update(dt, pointer)`, `draw(canvas)`; the OS adds Save/Run/Back. A single pointer abstraction covers mouse and touch.
- **All cart data stays in `cart.json`** (anims, sounds, instruments, songs) so carts remain one folder and easy to share.
- **Sequencer in Lua** (16th-note steps at frame granularity) — accurate enough at 60 Hz; the C mixer does the synthesis.
- **Library generated, not drawn**: theme palettes + symmetric creature generator + templated items; rule-based composer (progression, scale walk, bass, drums); parametric voxel builders. Same seed → same files.

## Testing
Lua unit tests drive every app through its pointer/keys; the scenario `scenario_kite_tools.lua` opens each app, paints, adds a note, runs Dungeon Dash (music starts) and saves; generator determinism is covered by the asset test.

## Risks / Trade-offs
- Procedural pixel art is simple; M10 adds a curation pass and more variety.
