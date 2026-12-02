# Byte Storm Lua API

Everything under `data/core/scripts/` (and every mod) runs in Lua 5.4 and talks to the engine through the global table `bs`. The engine calls the global functions `update(dt)` (fixed 60 Hz) and `draw()` returned by `scripts/main.lua`.

Colours are `0xRRGGBBAA` integers. 3D units are metres; `y` is up.

`tools/check_api_docs.py` fails the build when a function the engine registers is missing here.

## General

| Function | What it does |
|---|---|
| `bs.log(...)` | Write a line to the log. |
| `bs.time()` | Simulated seconds since start. |
| `bs.frames()` | Number of fixed steps since start. |
| `bs.screen_size()` | Width and height of the internal screen (480 × 270). |
| `bs.read(path)` | Contents of a data file (`core/` plus mods), or nil. |
| `bs.list_dir(path)` | Sorted names in a data folder, merged over all mounts. |
| `bs.locale()` | The system language, e.g. `"de"`. |

## 3D

| Function | What it does |
|---|---|
| `bs.mesh_cube(half)` | A cube mesh with half size `half`. |
| `bs.mesh_build(verts, indices)` | A mesh from 8 floats per vertex (position, normal, uv) and 0-based indices. |
| `bs.mesh_info(mesh)` | Vertex and index counts. |
| `bs.draw(mesh, opts)` | Draw a mesh this frame. `opts`: `x, y, z, yaw, pitch, roll, sx, sy, sz` or `scale`, `color`, `tex`, `uv`, `rough`, `metal`, `emissive`, `unlit`, `billboard`, `alpha_test`, `no_shadow`. |
| `bs.draw_count()` | Draw calls queued so far. |
| `bs.camera(ex, ey, ez, tx, ty, tz, fov)` | Eye, target and field of view in degrees. |
| `bs.light(dx, dy, dz, r, g, b, ar, ag, ab)` | Sun direction, sun colour and ambient colour. |
| `bs.point_light(x, y, z, r, g, b, range)` | A point light for this frame; returns its index. |
| `bs.shadow_light(i)` | Give point light `i` a shadow cube (high quality only). |
| `bs.clear(r, g, b)` | Background colour. |
| `bs.sky(hour, storm)` | Sky for a time of day (0–24) and storm strength (0–1). |
| `bs.fog(density, height)` | Height fog. |
| `bs.water(x0, z0, x1, z1, y, r, g, b)` | A water rectangle for this frame; false when there are too many. |
| `bs.render_settings(t)` | `tier` (`"high"`/`"mobile"`), `dither`, `bloom`, `shafts`, `exposure`, `shadow_radius`, `comfort` (VR edge darkening 0–1). |
| `bs.emit(kind, x, y, z, n, spread, ...)` | Spawn particles (`"fire"`, `"smoke"`, `"spark"`, `"rain"`, `"magic"`). |
| `bs.particle_count()` | Live particles. |
| `bs.wind(x, y, z)` | Wind for particles. |
| `bs.xr_origin(x, y, z, yaw)` | Where the player stands in VR; returns whether VR is active. |
| `bs.xr_active()` | Whether a WebXR session is running. |

## Voxels

| Function | What it does |
|---|---|
| `bs.vox_load(path)` | Load a MagicaVoxel `.vox` data file. |
| `bs.vox_parse(bytes)` | A model from `.vox` bytes. |
| `bs.vox_frames(model)` | Frame count and size (x, y, z). |
| `bs.vox_mesh(model, frame)` | A mesh of one frame (greedy meshed). |
| `bs.vox_palette(model)` | The model's palette as a texture. |

## Textures, 2D and pictures

| Function | What it does |
|---|---|
| `bs.texture(path)` | Load a PNG data file as a texture. |
| `bs.texture_new(w, h)` | A blank texture you can draw into (a canvas). |
| `bs.texture_set(tex, x, y, rgba)` / `bs.texture_get(tex, x, y)` | One pixel. |
| `bs.texture_size(tex)` | Width and height. |
| `bs.png_encode(tex)` / `bs.png_decode(bytes)` | PNG bytes from a texture, and back. |
| `bs.png_write(path, tex)` | Write a PNG file (tools only). |
| `bs.mkdir(path)` / `bs.write_file(path, data)` | Files for tools (`--tool`, `--out`). |
| `bs.rect(x, y, w, h, rgba)` | A screen rectangle on top of the 3D view. |
| `bs.image(tex, x, y, w, h, u0, v0, u1, v1, rgba)` | A texture on screen. |
| `bs.text(s, x, y, rgba)` / `bs.text_width(s)` | Pixel-font text. |
| `bs.quad_count()` | 2D quads queued so far. |

Canvas methods (on textures from `bs.texture_new`): `tex:clear(c)`, `tex:pset(x, y, c)`, `tex:line(x0, y0, x1, y1, c)`, `tex:rect(x, y, w, h, c)`, `tex:fill(x, y, w, h, c)`, `tex:circ(x, y, r, c, filled)`, `tex:text(s, x, y, c)`, `tex:blit(src, sx, sy, sw, sh, dx, dy, flip, scale)`, `tex:stretch(src, sx, sy, sw, sh, dx, dy, dw, dh, flip)`.

## Input

| Function | What it does |
|---|---|
| `bs.key_down(name)` / `bs.key_pressed(name)` / `bs.key_released(name)` | Keyboard, by SDL key name (`"E"`, `"Escape"`, `"Left Ctrl"`). |
| `bs.mouse()` | x, y (internal pixels), dx, dy, wheel. |
| `bs.mouse_down(b)` / `bs.mouse_pressed(b)` | Mouse buttons (1 = left). |
| `bs.capture_mouse(on)` | Hide and lock the mouse for looking around. |
| `bs.pad_down(name)` / `bs.pad_pressed(name)` / `bs.pad_axis(name)` | Gamepad buttons (`"a"`, `"b"`, `"x"`, `"y"`, ...) and axes (`"leftx"`, `"righty"`, ...). |
| `bs.touches()` | Fingers: `{id, x, y, began, ended}`. |
| `bs.last_device()` | `"keyboard"`, `"mouse"`, `"gamepad"` or `"touch"`. |
| `bs.text_input()` | Characters typed this step. |
| `bs.inject_key`, `bs.inject_mouse_button`, `bs.inject_mouse_move`, `bs.inject_pad_button`, `bs.inject_pad_axis`, `bs.inject_touch`, `bs.inject_text`, `bs.input_end_step` | Test and scenario hooks: they feed the same paths as real devices. |

## Sound

| Function | What it does |
|---|---|
| `bs.tone(t)` | Play a voice: `wave`, `freq`, `dur`, `vol`, `a`, `d`, `s`, `r`, `slide`, `duty`, `fm`, `fm_depth`, `lfo`, `lfo_depth`, `cutoff`, `crush`, `delay`, `reverb`. Returns its id. |
| `bs.sound_stop_all()` | Silence. |
| `bs.sound_active()` | Voices playing. |

## Saves and the player's files

| Function | What it does |
|---|---|
| `bs.save_write(name, data)` / `bs.save_read(name)` / `bs.save_remove(name)` | Small named saves (progress, settings). |
| `bs.user_write(path, data)` / `bs.user_read(path)` / `bs.user_list(dir)` / `bs.user_remove(path)` | The player's own files (carts, exports, imports). Paths: `[a-z0-9_.-/]`, no `..`. |
| `bs.user_root()` | Where those files are, to show the player. |
| `bs.offer_file(path)` | In the browser, download one of the player's files; elsewhere returns false. |
| `bs.screenshot(path)` | Save the screen as PNG (scenarios). |

## The KITE-16

`bs.kite_new()` makes a fantasy computer. Methods:

| Method | What it does |
|---|---|
| `m:load(lang, code, debug)` | Compile and start a program (`"python"`, `"asm"`, `"c"`, `"scheme"`, `"haskell"`). |
| `m:reset()` | Stop and clear. |
| `m:sprites(png)` / `m:json(name, text)` | Give the program its sprite sheet and data. |
| `m:frame({left, right, up, down, a, b})` | Run one frame. |
| `m:screen()` | The 240 × 135 screen texture. |
| `m:status()` | `"ok"`, `"done"` or `"error"`, then message, line and where. |
| `m:console()` / `m:print(s)` | The console text. |
| `m:disasm()` | Assembly listing of the compiled program. |
| `m:global(name)` / `m:set_global(name, v)` | Read or set a program global. |
| `m:peek(addr)` | Read one word of the program's RAM (what LOAD and peek see). |
| `m:budget(n)` | Instructions per frame. |
| `m:music()` | The song the program asked for since the last call. |
| `m:frames()` | Frames run so far. |
| `m:model(16 or 32)` | Make it a KITE-16 or a KITE-32 (right after `m:reset()`); returns the screen size. |
| `m:mouse(x, y, left, right)` | Where the mouse is, in KITE screen pixels, and its buttons. |
| `m:save_dirty()` | True once after the program called `save()`; the host then writes its `_save` global. |
