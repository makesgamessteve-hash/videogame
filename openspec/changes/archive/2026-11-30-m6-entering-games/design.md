# Design

## Context
Carts run on the KITE-16 VM with the Game Kit (M3). The renderer (M2) handles lights, water, billboards and particles.

## Goals / Non-Goals
**Goals:** projection, first-person play, wand, companion, backpack, Night 1. **Non-Goals:** side-view carts in 3D (later), voxel things (M10), village and storm (M7).

## Decisions
- **No second simulation**: the 3D view only *reads* the VM (`m:global`) and *writes* analog input globals; all rules stay in the cart and kit, so the 2D and 3D games can never disagree.
- **World mesh** is rebuilt only when the level changes; faces are emitted only toward open tiles; UVs address the sprite cell inside the cart's sheet (with a tiny inset against bleeding), so walls show the cart's own pixel art.
- **Scale**: one tile = 1.25 m, walls two tiles high; eye height 1.0 m (a kid inside a game).
- **Backpack balance** lives in Lua (`enter/backpack.lua`): per-item and total caps per stat.

## Testing
Lua unit tests for the world builder, backpack, story and the inside mode (moving, wand, hints, leaving, winning, crashing); scenarios `scenario_night1.lua` (the whole first night) and `scenario_enter_cart.lua` (enter Dungeon Dash from the KITE).

## Risks / Trade-offs
- Converting the things list every frame is fine for ~50 things; a leaner query can come later.
