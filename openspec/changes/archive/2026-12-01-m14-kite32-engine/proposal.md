# Proposal

## Why
The genre library (farming, shooters, tactics, strategy, space flight...) needs a stronger fantasy computer than the KITE-16. The KITE-16 must stay unchanged as the beginner machine.

## What Changes
- **KITE-32 model**, opted into with `"machine": "kite32"` in `cart.json`:
  - A 320×180 screen, shown at 1.5× on the KITE.
  - 64 colours, any of which `pal` can change.
  - A CPU budget of 2M instructions per frame.
  - Memory grows to 131072 words, so the bigger screen fits in video memory.
- **New functions, on both machines:**
  - Drawing: `sspr`, and multi-cell `spr`.
  - Buttons C, D and START.
  - Mouse: `mouse_x`, `mouse_y`, `mouse_btn`, `mouse_btnp`. On the KITE-32 a click no longer counts as the A button.
  - Saves: `save` and `load`, kept per cart in `saves/<id>.json`.
  - Text: `tr` reads the cart's `strings` for `LANG`.
  - `GORE`: true unless the player switched off the new Settings option "Blood and gore".
- **Raycaster chip (`r3_…`)**: textured walls, floors and ceilings from the sprite sheet, sliding doors, billboard sprites with a depth buffer, fog, eye height and pitch, `r3_ray` and `r3_solid`.
- **Vector chip (`v3_…`)**: meshes the cart builds with `v3_vert` and `v3_face`, a z-buffer, flat shading, wireframe, near-plane clipping, lines, points and screen projection.
- **Bindings:**
  - C prototypes in `kite.h`, where `SCREEN_W`/`SCREEN_H` become runtime values.
  - Scheme fidelity stubs.
  - The book *The KITE-32* (EN/DE).
  - The cart *KITE-32 Tour*.

## Impact
- C: `kite/ray3.[ch]` and `kite/vec3.[ch]` are new; `machine.[ch]`, `vm.h`, canvas (`stretch`), texture (`resize`) and `api_kite.c` change.
- Lua:
  - `kite/cart.lua`: model, saves, `LANG`/`GORE`.
  - `kite/os.lua`: display, mouse, buttons, and a fix so clicks only reach rows shown on the cart page.
  - Also `main.lua`, `input.lua` and `settings.lua`.
