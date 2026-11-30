# Proposal

## Why
Byte Storm is about *making* games. After M3 the player can only edit code. M4 adds the creative tools — sprites, animations, levels, sound effects, instruments and music — and a sample library to start from, so a kid can build a whole cart on the KITE-16.

## What Changes
- KITE OS apps: Art (sprite editor), Anim (animator), Level (level editor, "peek in 3D" placeholder until M6), Sound (effects + synth instruments), Music (piano roll, four tracks), Library (browser that copies assets into the cart).
- Carts gain `anims`, `sounds`, `instruments`, `songs`, `voxels`, `music` in `cart.json`; the Game Kit animates things, plays the cart's named sounds and starts its music; new natives `sfx("name")` and `music("name")`.
- Music sequencer in Lua plays cart songs while a cart runs and in the editors.
- Saving writes every cart file (sprites, levels, cart.json, code).
- Sample library v1 from deterministic generators: 10 themes × 16 sprites (tiles, creatures with a second animation frame, items, a hero) = 160 sprites + 50 animations, 40 sound effects in 8 families, 20 instruments, 5 songs, 30 voxel models + 5 animated ones.
- Third sample cart, Dungeon Dash, built only from the library.
- In-memory PNG encode/decode for the sprite editor; `require` now works inside scenario coroutines.

## Capabilities
### New Capabilities
- `creative-tools`: the KITE apps for art, animation, levels, sound and music.
- `sample-library`: the built-in, CC BY 4.0 library of sprites, sounds, instruments, songs and voxel models.

### Modified Capabilities

## Impact
`data/core/scripts/kite/apps/*`, `kite/ui.lua`, `audio/sequencer.lua`, generators in `scripts/tools/gen/*`, `data/core/library/**`, `data/core/carts/dungeon_dash`, `src/kite/machine.c` (sfx by name, music), `src/core/image.c`.
