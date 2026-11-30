# Proposal

## Why

M0 proved the toolchain. M1 turns the engine into something a game can be built on: input on every platform (including automatic touch controls on phones), a 2D layer for HUD and text, sound, English/German text, saves, point lights, and a first-person player walking through a graybox bedroom. It also adds the scenario-test runner that later milestones use for automated game tests.

## What Changes

- Input: keyboard, mouse (captured look), gamepad and multi-touch state with per-step edge detection; Lua maps actions to devices; touch mode switches on automatically on the first touch and off on keyboard/mouse/gamepad use.
- 2D layer: textures loaded from PNG, batched quads, an 8×8 Latin-1 bitmap font (public domain font8x8), drawn over the 3D scene at internal resolution.
- Audio: software mixer with oscillator voices (sine, square, saw, triangle, noise) and ADSR envelopes, driven through an SDL audio stream.
- Lighting: up to 8 point lights in addition to the sun.
- Localization: string tables for `en` and `de`, system-locale detection, runtime switching, completeness test.
- Saves: JSON saves in the user's preference folder (IndexedDB on the web), safe file names only.
- Gameplay: first-person controller with collision, graybox bedroom, interaction prompt at the KITE-16 desk.
- Testing: `--scenario` runs a Lua coroutine that drives the real game loop frame by frame; `bs.screenshot` writes PNGs of the low-res target; hot reload with F5.
- glTF loading moves to M2, where the procedural generators first need it.

## Capabilities

### New Capabilities
- `input-controls`: device input, action mapping and automatic touch mode.
- `ui-2d`: textures, 2D quads and bitmap text over the 3D view.
- `audio`: synthesized sound playback.
- `localization`: English/German text and language selection.
- `save-system`: persistent save data on desktop and web.
- `first-person`: moving and looking around the bedroom and interacting with objects.
- `game-testing`: scripted, frame-accurate game tests and screenshots.

### Modified Capabilities

## Impact

New C modules `src/core/input.c`, `src/render/sprite2d.c`, `src/render/texture.c`, `src/audio/mixer.c`, `src/core/save.c`; new Lua modules under `data/core/scripts/`; new third-party files stb_image_write (PD/MIT) and font8x8 (public domain).
