# Design

## One machine, two models
`kite_machine_set_model` resizes the screen texture in place, so Lua's borrowed screen handle stays valid, and sets the budget and `SCREEN_W`/`SCREEN_H`. `reset()` always returns to a KITE-16, and `cart.boot` sets the model again from `cart.json`, so old carts never change.

The new functions are registered on both models; the book teaches them as KITE-32 features. Being able to use them on the KITE-16 costs nothing and keeps every language binding the same.

## Chips in native code
Running a 3D renderer pixel by pixel in KITE bytecode would be far too slow, so the chips are native, like the hardware in a real console.

Their APIs take only numbers, strings and lists of strings, because KITE C has no dicts and Scheme lists are pairs:
- tiles are set with `r3_tile(...)` calls;
- meshes are built with `v3_vert`/`v3_face`;
- `r3_map` accepts both Python/C lists and Scheme lists.

Both chips draw true colour into the screen; their shading and fog have no palette.

### Raycaster
- DDA over the grid.
- Doors are a plane through the middle of their cell, sliding sideways by their `open` value.
- Floors and ceilings are cast per pixel, with per-cell textures.
- Sprites are sorted far to near and depth-tested per column.

### Vector chip
- Euler rotation Ry·Rx·Rz in a left-handed frame (x right, y up, z forward).
- Back faces are culled by the outward normal of counter-clockwise faces.
- Near-plane clipping, then edge-function rasterisation with an inverse-z buffer.

## Saves
`save`/`load` live in the VM global `_save` and raise a dirty flag. After each frame the host (`cart.persist`) writes `_save` as JSON to `saves/<id>.json`, with the `my_` prefix dropped. A remix therefore shares saves with its original. `cart.boot` loads the file back, and broken files are ignored.
