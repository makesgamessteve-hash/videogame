# Design

## Context
M6 made carts enterable in first person. The renderer, the particles and the `player` controller are reused outdoors.

## Goals / Non-Goals
**Goals:** one village district, the storm night with director, Glitchlings and boss, days 1–4, basic WebXR, touch polish, v0.1 release. **Non-Goals:** other districts, NPC dialogue (M11), hand tracking, an XR UI for the KITE screen (it stays a flat view).

## Decisions
- **Difficulty budget** (`storm/director.lua`):
  - Regular glitchlings are clamped to 1–4 hp, and speed is clamped too.
  - A night spends `8 + 3 × level` points, where each design costs `hp + speed`.
  - Bosses get fixed stats.
  - Weights favour published games with more plays and stars.
  - Broken numbers (NaN, huge values) fall back to defaults, so no cart can break the night.
- **Gentle combat**: contact costs one heart with a cooldown. At zero hearts you "faint" and restart at the street's start with full hearts. Nothing is lost.
- **WebXR in C, sessions in JS**:
  - `web/webxr.js` owns the session and the frame loop. Each XR frame it writes the eye views, projections and viewports into WASM memory and calls `bs_xr_frame`, which ticks the game once and renders each eye with `bs_render_frame_xr`.
  - The game's yaw and position become the XR origin (`bs.xr_origin`), so headset motion adds on top of stick movement.
  - `SDL_AppIterate` skips frames while the headset drives them.
  - The layer framebuffer is registered in emscripten's GL id table so C can bind it.
- **Sampler hygiene**: every sampler of the post shader gets a texture of its own kind before each pass, because WebGL validates even samplers a pass ignores.

## Testing
- Lua unit tests: director (normalizing, budget, boss), Glitchlings (chase, damage, wand cone, walls), touch labels.
- Scenario `scenario_storm.lua`: the full storm night through to the boss.
- Web smoke: a fake `navigator.xr` headset runs 30 stereo frames without errors, and any GL_INVALID message fails the run.

## Risks / Trade-offs
- WebXR is tested only against a mock. Real headsets (Quest browser) still need a manual check at the play-test.
- In VR the 2D HUD is drawn per eye at screen depth. A world-space HUD can come later.
