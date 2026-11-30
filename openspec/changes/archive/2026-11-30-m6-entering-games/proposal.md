# Proposal

## Why
The heart of Byte Storm's story: on the first night, lightning lets you step *into* your own games. M6 builds the 3D projection of any cartridge, first-person play with the Patch Wand, the companion Pixel, a backpack that carries upgrades between games, and the Night-1 lightning beat.

## What Changes
- 2D→3D projection: each level becomes a 3D world — wall tiles become walls textured with the cart's own pixel-art sprites, floors become floors, light tiles become point lights, water tiles become water, exits glow; things are lit billboards using their (animated) sprites; bosses are bigger.
- The cart keeps running on its KITE-16; the first-person controls steer the cart's player with analog movement (`_move_x/_move_y`) and aim (`_face_x/_face_y`), the Game Kit reads them; A swings the Patch Wand (magic sparks, sound).
- HUD inside games (hearts, score, the kit's messages), red hurt flash, Pixel the cat follows you and gives hints when you stand still.
- Backpack: upgrades collected inside a game are kept (normalized per stat, capped in total) and give bonuses in every other game.
- Story: on day 1, going to bed triggers the lightning cutscene and pulls you into a game; afterwards you wake on day 2 with the Patch Wand, and the KITE OS shows an "Enter" button while a cart runs.
- Robustness: assembler register numbers are range-checked before conversion (fuzzer find), instruction operands are masked when encoded, and the VM rejects bad constant indices.

## Capabilities
### New Capabilities
- `game-entering`: stepping into a running cart and playing it in first person.
- `inventory-loot`: the backpack and its balance rules.
- `story-campaign`: the story beats of the campaign (Night 1 in this change).

### Modified Capabilities

## Impact
`scripts/enter/*`, `scripts/story.lua`, `main.lua`, `kite/os.lua`, `kit.py`, `src/script/api_kite.c` (`set_global`), `src/kite/asm.c`, `src/kite/vm.[ch]`.
