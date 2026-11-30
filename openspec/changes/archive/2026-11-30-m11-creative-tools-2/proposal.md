# Proposal

## Why
v1.0 needs the full creative toolset (voxels, tracker, Synth v2, peeking into levels in 3D) and a sample library big enough that kids can build many games from it.

## What Changes
- **Voxel editor** (new KITE OS app):
  - Models up to 32³.
  - A layer view with paint, erase, flood-fill and mirror tools.
  - A turnable isometric preview.
  - Frames for animation, with playback.
  - Model sizes 8, 16, 24 and 32.
  - Extrude from the selected sprite.
  - Models are saved as `.vox` in the cart's `voxels/` folder. Library models are used by name.
- **Voxel things in 3D**: a thing whose cart.json entry has `"voxel": "<model>"` is drawn as that (animated) model when you enter the game.
- **Peek in 3D**: the level editor's 3D button walks into the level being edited (kit: `_start_level`).
- **Tracker view** in the music editor: rows are steps, columns are tracks, and Z..M enter notes. Songs can now have up to 8 tracks.
- **Synth v2** in the mixer, as per-voice options:
  - 2-op FM.
  - LFO vibrato.
  - Low-pass filter.
  - Bitcrusher.
  - Sends to an echo bus and a reverb bus (damped combs).
  - The sound editor gets sliders for all of these.
- **Full v1.0 sample library** (generated, CC BY 4.0):

  | Asset | Count |
  |---|---|
  | Sprites (100 per theme) | 1,000 |
  | Animated sprite sets | 200 |
  | Voxel models (extruded from sprites) | 300 |
  | Animated voxel sets | 105 |
  | Synth presets | 160 |
  | Sound effects (12 families) | 300 |
  | Songs (themes × moods) | 50 |
  | Sample carts | 30 |

  The 22 new carts are four kinds of game in Blocks, Python, C, Scheme and Haskell, plus two assembler demos. Every level is checked to be solvable.
- **Library app**: paging for long lists and tall sheets.
- **Fixes:**
  - `m:set_global` keeps integers as integers.
  - `bs.vox_parse(bytes)` loads models from memory.

## Capabilities
### Modified Capabilities
- `creative-tools`: the voxel editor, tracker view, Synth v2 controls and peek in 3D.
- `sample-library`: the v1.0 library sizes.
- `audio`: Synth v2.
- `game-entering`: voxel things.

## Impact
New `kite/apps/voxel.lua`, `kite/voxfile.lua` and `tools/gen/samples.lua`. Changes to `audio/mixer.[ch]`, `api.c`, `api_kite.c`, `cart.lua`, `os.lua`, `main.lua`, `inside.lua`, `kit.py`, the music, sound and library apps, the generators (pixels, sounds, music, voxels) and the regenerated `data/core` assets.
