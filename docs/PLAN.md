# BYTE STORM: Concept & Implementation Plan

> Approved 2026-11-30. Work proceeds autonomously through M7, then a play-test checkpoint.
> *Byte Storm* (game) and *KITE-16* (fantasy computer) are working titles and easy to change.

---

## 0. Your decisions (from the Q&A)

| # | Topic | Decision |
|---|-------|----------|
| 1 | Audience & tone | **Kids / educational.** Gentle, with a strong tutorial curriculum. Enemies are mischievous, not threatening. |
| 2 | Language fidelity | **Real safe subsets.** In-game C/Python/Scheme/Haskell code is valid real code. Assembler is the fantasy CPU's own ISA. |
| 3 | Game model | **Shared grid world.** One engine world model, drawn in 2D on the monitor and in first-person 3D when you enter it. |
| 4 | Assets | **Procedural generators** in the repo produce all samples and world art (CC BY 4.0). |
| 5 | Structure | **Campaign (~9 days) + sandbox** afterwards. |
| 6 | Invaders | **Your published games + built-in carts**, scaled to a difficulty budget. |
| 7 | Progression | **All four:** simulated audience, in-game economy, loot that crosses worlds, real cartridge sharing. |
| 8 | Coverage | **≥95% lines for C and for Lua, each enforced separately.** Only a documented list of thin platform glue is excluded. |
| 9 | First milestone | **Vertical slice** of the whole loop on all platforms. |
| 10 | Text languages | **English + German** from the start, including the help books. |
| 11 | Beginners (added after the v0.1 play-test) | **KITE Blocks**, a Scratch-like visual language, is the first language. Blocks compile to KITE Python, which you can always look at. |

---

## 1. The concept, fleshed out

### 1.1 Premise

You are a kid who codes games as a hobby, living in the small village of **Willowbrook** (German: *Weidenbach*). **Grandma Ada** is a retired programmer. She gave you her old **KITE-16** fantasy computer and a shelf of hand-written manuals. The name is a nod to Franklin's kite in the thunderstorm. You make games on the KITE and post them to **KITE-Net**, a simulated, offline community of virtual players.

On **Night 1**, lightning hits the house antenna. You and your pet (cat or dog, you pick; default name **Pixel**) get zapped. From then on you can **step into any game on the KITE as a first-person character**. On **Night 4**, a **colorful magic storm** (aurora-colored lightning) rolls over Willowbrook. It tears small rifts between the cartridges and the real world. Enemies, loot and bosses from your games spill into the village as mischievous **Glitchlings**, and you have to set things right.

**Kid-friendly framing.** Nobody dies. Your first tool is the **Patch Wand**, which shoots "patch sparks". It *fixes* Glitchlings: they burst into pixel confetti and fly home to their cartridge. When your energy hits zero you get "zapped home" to your bed. The only cost is the loot you hadn't banked yet. Bosses are big and silly, for example *The Infinite Loop* (a snake that chases its tail) or *The Big Glitch* (the finale, a patchwork of pieces from all your games).

### 1.2 The core loop

```
 DAY (bedroom, first-person)                    NIGHT
 ┌───────────────────────────────┐            ┌──────────────────────────────────┐
 │ read books → code on KITE     │            │ enter a cartridge (first person) │
 │ draw/compose/design           │  go to bed │   collect loot & upgrades        │
 │ publish to KITE-Net           │ ─────────► │   defeat its boss                │
 │ read reviews, earn coins      │            │ after Night 4: defend the village│
 │ buy upgrades in the shop      │ ◄───────── │   from Glitchlings & bosses      │
 └───────────────────────────────┘  wake up   └──────────────────────────────────┘
        ▲                                                   │
        └──── loot & story unlock new tools, languages ─────┘
```

- **Time only moves forward when you go to bed.** There are no timers and no pressure.
- **What you build matters.** Your games turn into worlds you play, levels you raid for loot, and the source of the village invaders.

### 1.3 The bedroom (hub)

The whole game is first-person 3D. The bedroom is the hub. Everything in it is diegetic:

- **Desk with the KITE-16.** Sit down and the monitor fills the screen, with a subtle CRT curve. The screen gives off real light: at night it lights your room and hands.
- **Bookshelf.** The online help lives here as physical books. You can pull one out, flip pages, and **search all books** with the magnifier. Example code has a *Try it* button that copies it into the KITE.
- **Window.** It shows the village, the real-time sky, the weather and, later, the storm.
- **Bed.** Sleeping moves the game from day to night or night to day, and saves.
- **Poster wall.** Each published game gets a poster, generated automatically from its title sprite.
- **Trophy shelf** for achievements. **Pet bed and room decorations** can be bought in the shop. Lamps you buy really do change the lighting.

### 1.4 The KITE-16 fantasy computer

| Aspect | Spec (base → upgradable via shop) |
|---|---|
| Game display | 256×144, 16 colors → 32 → 64 |
| OS/editor display | 640×360 (8×12 font = 80×30 text cells, readable for kids) |
| Sound | 4 channels → 8, synth + samples |
| Memory | 64K words → 256K (generous; upgrades are rewards, not walls) |
| CPU | **K16 VM**: 16 registers, word-addressed memory, memory-mapped video/sound, `SYS` calls |
| Safety | Cycle budget per frame, memory caps, no host access, deterministic |
| Storage | Cartridges = folders (see §2.4) |

**Desktop apps:** Code · Sprites · Voxels · Animator · Levels · Music · Synth · SFX · Library · KITE-Net (publish, reviews, shop) · Settings.

### 1.5 Six languages, one CPU

Every language compiles to **K16 bytecode**, and the **assembler is that bytecode's text form**. A **"Show me the assembly"** button sits next to your Python, C, Scheme or Haskell and shows what it compiles to. This one debugger (breakpoints, stepping, variable/register watch) works for all six languages.

**KITE Blocks** is the on-ramp. Programs are snapped together from coloured blocks (events, motion, looks, sound, control, variables, operators, game kit), with no typing, using mouse, touch or gamepad. A blocks program compiles to readable **KITE Python** through the same Game Kit. A **"Show me the Python"** button shows the code side by side and highlights the block under the cursor. **"Convert to Python"** turns a project into a text project when you are ready (one way only).

| Language | Safe real subset (examples) | Files |
|---|---|---|
| **KITE Blocks** | Scratch-like blocks: when-events (start, every frame, key/button, touch, bump), move/turn/jump, say, set sprite, play sound, repeat/forever/if/else, wait, variables and lists, maths and comparisons, spawn enemy/loot/boss. Becomes KITE Python. | `.blocks` (JSON) |
| **KITE Assembler** | K16 ISA: registers, labels, jumps, stack, `SYS` calls, memory-mapped I/O | `.asm` |
| **KITE Python** | Python 3 subset: functions, if/elif/while/for, lists, dicts, tuples, strings, simple classes, `from kite import *`. No `eval`/`exec`, I/O or other imports. | `.py` |
| **KITE C** | C99 subset: int/float/char/bool, arrays, structs, functions, control flow, `#include "kite.h"`, `#define` constants. Bounds-checked arrays, no pointer arithmetic, static allocation only. | `.c` |
| **KITE Scheme** | R7RS-small subset: define, lambda, let/let*/named let, cond/if/case, lists/vectors/strings, proper tail calls. No call/cc. | `.scm` |
| **KITE Haskell** | Haskell 2010 subset: ADTs, pattern matching, guards, where/let, list comprehensions, Hindley–Milner inference, built-in Num/Eq/Ord/Show only, lazy (call-by-need) evaluation. Games follow a pure `update`/`draw` style. | `.hs` |

- **Kid-friendly errors.** Every error message is in **English or German** and links to the matching book page.
- **Fidelity guarantee.** A CI job compiles every sample program with the real toolchain to prove the subsets really are subsets: gcc for C, CPython for Python (including every compiled Blocks sample), chibi-scheme for Scheme, GHC for Haskell. Each check runs against a small `kite` stub module.

### 1.6 The game model: why every game has levels, loot, enemies and bosses

The **KITE Game Kit** gives every cartridge one structured world model:

- **Levels.** Each level is a grid of tiles with layers: floor, wall (with height in voxel units), ceiling/sky, decoration. Some tiles are **special**: light (torch, lamp), water, lava, fog zone, door, exit.
- **Entities.** Entities have a type: `player`, `enemy`, `boss`, `loot`, `upgrade`, `key`, `door`, `npc`, `projectile`, `trigger`. Each has a sprite, an optional voxel model and stats (energy, speed, power).
- **Behavior.** Behavior is code in the cartridge's language, using callbacks such as `on_start`, `on_update`, `think(enemy)`, `boss_phase(boss)`, `on_pickup(item)`.
- **Two views of one simulation.** On the monitor, the cartridge draws in **top-down** or **side view**. When you **enter** it, the same simulation renders in first-person 3D:
  - Wall tiles extrude into walls.
  - Light tiles become real lights, and water, fog and fire tiles become the engine's realistic effects.
  - Sprites become lit billboards, or 3D models if the entity has voxels. Any sprite can also be auto-extruded into a voxel model.
  - Side-view games become a 3D corridor, with jumping and gravity kept.
- **Publishing checklist.** You can only publish a cartridge that has at least one level, enemy type, boss and loot/upgrade. That makes the requirement part of the teaching ("a good game has…").

### 1.7 Editors (all inside KITE OS)

| Editor | v1 features |
|---|---|
| **Code** | Syntax highlighting (5 languages), API autocomplete, snippet palette (touch-friendly), error squiggles, run/stop, debugger, show-assembly |
| **Sprites** | 8×8 to 32×32, palette, pencil/line/rect/circle/fill/select/mirror/rotate, onion skin |
| **Voxels** | Up to 32³, slice view + orbit preview, paint/erase/fill/mirror, *extrude from sprite* |
| **Animator** | One timeline for **sprites and voxels**: frames, durations, tags (idle/walk/attack/hurt), preview |
| **Levels** | Tile painting, entity placement, special tiles, 2D test-play and **"peek in 3D"** |
| **Music** | Pattern-based songs. **Piano-roll view** is kid-friendly and the default; a **tracker view** comes later. Up to 8 channels, song arranger. |
| **Synth** | Instrument presets: 2 oscillators (sine/square/pulse/saw/triangle/noise/wavetable), ADSR, filter, LFO, later 2-op FM, effects (delay, reverb, bitcrush) |
| **SFX** | Parameter-based effect generator with families (jump, coin, laser, boom, hurt, power-up) plus *randomize* and *mutate* |
| **Library** | Browse, search and preview the sample library and insert items into your cartridge. CC BY credits are added to the cart automatically. |

### 1.8 The sample library (procedurally generated, CC BY 4.0)

| Category | Vertical slice | v1.0 target |
|---|---|---|
| Sprites (characters, enemies, items, tiles across ~10 themes: dungeon, forest, space, ocean, candy, city, spooky-cute, desert, ice, volcano) | 150 | 1,000+ |
| Animated sprite sets | 20 | 200 |
| Voxel models (fixed) | 30 | 300 |
| Animated voxel sets | 5 | 100 |
| Music tracks | 5 | 50 |
| Synth presets | 20 | 150 |
| Sound effects | 40 | 300 |
| Sample cartridges (genre × language) | 3 | 30 |

### 1.9 The books (online help, EN + DE)

In the story, Grandma Ada wrote them, so they have a warm voice. Each book has **tutorial chapters with challenges** and a **reference section**. The challenges are checked automatically: the KITE runs hidden tests against your code.

1. *KITE-16 User Guide* · 1b. *KITE Blocks* (a book) · 2. *KITE Python* · 3. *KITE Assembler* · 4. *KITE C* · 5. *KITE Scheme* · 6. *KITE Haskell* · 7. *Pixels, Voxels & Animation* · 8. *Music & Sound* · 9. *Game Design: Levels, Loot, Enemies & Bosses* (includes balancing) · plus story items such as letters and the diary.

- **Search.** Full-text search covers all books, is UTF-8 aware (handles ä/ö/ü/ß) and ranks results.
- **Tested examples.** Every code example in the books is compiled and run in CI.
- **On the web too.** The books are also published as HTML on the GitHub Page.

### 1.10 KITE-Net: audience, economy, loot, sharing

- **Simulated audience.** Virtual players have personalities: speedrunner, explorer, collector, casual, completionist. They **actually play your cartridge headlessly** in the VM, using grid pathfinding and goal-seeking. From real metrics (completion, stuck points, deaths per level, loot pacing, difficulty curve) they produce:
  - star ratings and kind, constructive reviews (template-based, EN/DE)
  - **bug reports from real runtime errors**, e.g. "Level 2 crashed: division by zero, line 14"
  - followers and coins
- **Economy.** Coins come in from plays and ratings. The **shop** sells KITE upgrades (colors, channels, memory), sample-library packs (unlocking gradually avoids overwhelm), books with advanced chapters, and room decorations.
- **Loot crosses worlds.** Items you find in one game go into your **backpack** and work in other games and in the village. Examples: Bubble Blaster, Freeze Ray, Magnet Gloves, Double-Jump Sneakers, Umbrella Shield. A **power-tier normalizer** clamps cheesy designs: a sword with 9,999 damage gets scaled down, and the game teaches *why*.
- **Real cartridge sharing.** Export and import a cartridge as a `.kite.zip` (a download/upload on the web). There is an optional **gallery on the GitHub Page**: carts are submitted as PRs to `gallery/` and you moderate them. Imported carts are untrusted. Their code only runs inside the sandboxed VM, and their data is JSON, never Lua.

### 1.11 Campaign (~9 days) and sandbox

| Day | Day: learn & build | Night |
|---|---|---|
| 1 | Unbox the KITE, read Grandma's letter, remix the sample cart *Pixel Garden* in **Blocks** (change numbers, colours, sprites), publish | Lightning hits. You and Pixel get zapped and are pulled into your game: first-person tutorial. You return with the **Patch Wand**. |
| 2 | Variables & loops in Blocks, then **"Show me the Python"**: the same game as text. Level editor. First reviews and coins. | Enter a sample cart to recover "lost loot". Loot now crosses worlds. |
| 3 | Functions & conditions: enemy AI and boss phases. Synth + SFX. First shop upgrade. | Enter *your own* game and fight the boss *you* designed. |
| 4 | Music editor. The KITE's boot code glitches: a guided fix in **Assembler**. | **The magic storm arrives.** First Glitchlings in your street. |
| 5 | Lists & state machines. **C** from Grandma's old notes. | Village: park & playground (lava tiles on the slide!), mini-boss. |
| 6 | Recursion in **Scheme** (fractal trees). Voxel editor. | Village: river & bridge. Rising water, rain, fog. |
| 7 | Pure functions & types in **Haskell** (the clock-tower timing puzzle). | Village: clock tower. The storm gets stronger. |
| 8 | Guided big project: the *Storm Shield* game, using everything learned. | **Finale: The Big Glitch.** First inside a cartridge stitched from all your games, then on the village square. |
| 9 | Village festival: your games on the big screen. Credits. | **Sandbox:** the Storm Machine (storms on demand), free play, New Game+. |

- **Storm director.** Each night it builds an invasion from your published carts, weighted by popularity, plus built-in carts. A **difficulty budget** scales and clamps the stats. Story bosses are always built in.
- **Characters.** Grandma Ada (video calls on the KITE), best friend and neighbor **Mo** (beta tester, gives coding challenges), a parent heard through the door, villagers who need help, and Pixel the pet, who gives hints inside games.
- **Teacher/parent mode.** Unlocks everything and turns off the economy grind, for classrooms.

### 1.12 Look & feel

- **"Realistic seen through a low-res lens."** The scene is rendered physically-based at a low internal resolution and upscaled with nearest-neighbor. The internal resolution is **480×270 by default**, with 320×180 and 640×360 as options.
- **Lighting & shadows.**
  - PBR-ish shading (GGX) with a sun/moon, sky light and tone mapping.
  - Shadow maps: cascaded for the sun/moon, cube maps for key point lights such as the desk lamp, fire and lightning.
  - SSAO at low resolution.
- **Effects.**
  - Volumetric fog with light shafts.
  - Fire and smoke: lit, soft particles with flickering point lights.
  - Water: animated normals, reflections, refraction, shore foam.
  - Rain, puddles, procedurally branching lightning with flash lighting and delayed thunder, and an aurora sky during the magic storm.
- **Sprites & voxels in 3D.** Sprites are lit billboards. Voxels are greedy-meshed with per-vertex AO.
- **Optional retro filters.** Dithering, palette limit, slight vignette and chromatic aberration (subtle, can be switched off).
- **Accessibility.** Adjustable text size, dyslexia-friendly font option, subtitles, colorblind-safe palettes, an invincibility/assist toggle, reduced flashing for lightning (photosensitivity), and remappable controls.

### 1.13 Platforms & controls

| Platform | Controls |
|---|---|
| Windows / Linux / macOS | Keyboard + mouse, gamepad |
| Web (desktop) | Same as desktop |
| Web (mobile) | **Switches to touch automatically** on the first touch or a coarse-pointer device: virtual sticks, action buttons, tap-to-interact. The KITE gets an on-screen code keyboard with a symbol row and snippets. |
| WebXR (immersive-vr) | Head tracking, thumbstick movement (smooth or teleport, snap turn), trigger = use item. The KITE monitor is a world-space panel you point at. A virtual keyboard is provided, and physical Bluetooth keyboards work. Each eye is rendered at low resolution for the retro look, with a comfort option for higher resolution. |

**Child safety.** There is **no real online communication and no data collection**. KITE-Net is entirely simulated, and sharing only happens through files or the moderated gallery. The WebXR mode shows the headset makers' age guidance.

---

## 2. Technical architecture

### 2.1 Overview

```
┌────────────────────────── data/ (beside the binary, moddable) ───────────────────────────┐
│  scripts/ (Lua: game flow, story, village, storm, combat, economy, audience, KITE OS,    │
│            all editors, UI, HUD, i18n, generators) · shaders/ (GLSL) · i18n/{en,de}/      │
│  books/{en,de}/ · fonts/ · models/ (glTF) · textures/ · scenes/ · library/ · carts/        │
└──────────────────────────────────────────────▲────────────────────────────────────────────┘
                                               │ VFS (dirs, zip, web packs) + mod overlay
┌──────────────────────────── C core engine (libbytestorm) ─────────────────────────────────┐
│ core: alloc, log, vfs, utf8, json, rng, hash, zip, search index                          │
│ platform: SDL3 app/window/input/touch/gamepad, GL context, web & WebXR bridge (glue)      │
│ render: GL 3.3 / GLES 3.0 backend, deferred pipeline, shadows, fog, water, particles,     │
│         sprites, voxel mesher, post, render-to-texture (KITE screen)                      │
│ audio: mixer, synth, sequencer, SFX generator, spatial audio                              │
│ kite: K16 VM, assembler, compilers (py, c, scm, hs), managed heap/GC, debugger, API       │
│ world: grid-world simulation, collision, raycast, pathfinding, cartridge model, 2D→3D     │
│ script: Lua 5.4 host + bindings, hot reload                                               │
└───────────────────────────────────────────────────────────────────────────────────────────┘
        thin main.c per platform            tests link the same library
```

**Split rule.** Things that are performance-critical, safety-critical or a trust boundary belong in **C**: rendering, audio DSP, VM/compilers, meshing, pathfinding, and parsing of untrusted carts. Everything about **rules, content, flow and UI** belongs in **Lua**, so it can be changed later without recompiling.

### 2.2 Key technical choices

| Area | Choice | Why |
|---|---|---|
| Language/standard | C17 | Supported by MSVC, clang, gcc and emscripten |
| Build | CMake + presets (`linux`, `windows`, `macos`, `web`, `coverage`) | One build description for all targets |
| Window/input/audio | **SDL3** (pinned release, FetchContent) | Required. Covers all 4 platforms. |
| Graphics API baseline | **OpenGL 3.3 core / GLES 3.0 (WebGL2)**, one shader source with an injected `#version` | Common ground for macOS (GL 4.1), WebGL2 and WebXR. No compute or geometry shaders. |
| GL loader | glad (generated, MIT) | Desktop only |
| Scripting | **Lua 5.4** (vendored, MIT) | Portable to wasm (LuaJIT isn't) |
| Images / audio files / models | stb_image, stb_vorbis, dr_wav, **cgltf** (glTF 2.0) | Single-header, permissive licenses |
| Voxels | **MagicaVoxel `.vox`** (multi-model = animation frames) | Modders can use common tools |
| Zip | miniz (MIT) | Cart export/import, packs |
| Untrusted data | JSON (own minimal parser or cJSON) | Carts never contain Lua |
| Math | Small in-house vec/mat/quat header | Ponytail: don't add a dependency for ~200 lines |
| Simulation | **Fixed 60 Hz timestep**, seeded RNG, own deterministic sin/cos for the VM | Replay-based tests, bot audience, cross-platform determinism |
| Threads | **None required** (single-threaded main loop + SDL audio) | GitHub Pages can't send COOP/COEP headers, so no SharedArrayBuffer and no wasm threads |

### 2.3 Rendering pipeline (per frame, at internal resolution)

1. **Shadow pass.** Two sun/moon cascades plus up to N cube shadows (lamp, fire, lightning).
2. **G-buffer.** Meshes, voxel chunks and sprite billboards (alpha-tested) write albedo, normal, roughness/metal and emissive.
3. **Lighting.** Directional + point + spot lights, sky ambient, SSAO.
4. **Forward pass** for transparent things: water (reflection + refraction), particles (fire, smoke, rain, sparks), lightning bolts.
5. **Volumetric fog.** Low-res ray-march against the shadow maps, then composite.
6. **Post.** Bloom, tone mapping, optional dither/palette, upscale to the window.

The **KITE screen** is a render-to-texture at 256×144 or 640×360. It is used as the monitor's emissive texture and also as a light source.

**Quality tiers:** desktop · mobile web · XR. The XR and mobile tiers use a forward path, fewer shadows and cheaper fog.

### 2.4 Data layout, mods, user files

```
<install>/bytestorm(.exe)        <install>/data/core/...     <install>/mods/<mod>/... (overlays data/)
<user pref dir>/saves/  carts/  settings.json  exports/        (web: IndexedDB via IDBFS)
```

- **Mod overlay.** Mods overlay `data/` by path: later mounts override earlier ones. Each mod has a `mod.json`, and there is an example mod.
- **Web data.** The web build loads `data/` as separate packs fetched beside the `.wasm`. The core pack loads up front and the sample-library packs load lazily, so assets are still not baked into the binary.
- **macOS.** Ships as a `.app` with `data/` inside `Contents/Resources`, plus a plain folder build. The engine searches `<exe dir>/data`, then the bundle resources, then `mods/`.

**Cartridge format** (shared by the library, sample carts and player carts):

```
my-game/
  cart.json            # title, author, language, view (top-down|side), palette, levels, credits
  code/main.py         # or .c / .scm / .hs / .asm
  sprites/*.png        # + *.anim.json (frames, durations, tags)
  voxels/*.vox
  levels/*.json        # grid layers, entities, special tiles
  music/*.song.json  synth/*.synth.json  sfx/*.sfx.json
```

### 2.5 Internationalization

- **String tables** live in `data/core/i18n/{en,de}/*.lua`, with plural rules and a runtime language switch.
- **Font** is a bitmap font covering Latin-1 and Latin Extended-A.
- **Localized content:** books, compiler errors, reviews, dialogue and in-world signage. For example, the village is *Willowbrook* in English and *Weidenbach* in German.
- **Not translated:** code keywords and API names stay English, just like in the real languages.
- **CI check:** every key exists in both languages and no placeholder strings are left.

---

## 3. Quality: testing, coverage, CI, process

### 3.1 Unit tests & coverage (≥95% each for C and Lua)

- **C.**
  - Framework: **utest.h** (single header, Unlicense), run via CTest.
  - Coverage: gcc `--coverage` + **gcovr** with `--fail-under-line 95`.
  - **Renderer code is not excluded.** It is tested for real on Linux CI with SDL3's offscreen driver and Mesa **llvmpipe**, including pixel-readback assertions.
- **Lua.**
  - Tests run *inside* the engine's headless mode, so the real bindings are available.
  - Framework: a small busted-style runner, with **LuaCov** (MIT, vendored) for coverage at ≥95%.
- **Exclusions** (documented in `docs/testing.md` and the gcovr/luacov configs): `main.c`, SDL window/GL-context creation, the WebXR/JS bridge, and the emscripten fetch shim. Automated game tests and web E2E tests cover these instead.
- **Fuzzing** (libFuzzer on Linux, short CI runs + corpus) covers the trust boundary: compilers, VM, cart loader, JSON, zip import, `.vox`/PNG/glTF loaders.

### 3.2 Automated game tests

1. **Scenario tests** (`tests/game/*.lua`). These drive the real game headlessly at accelerated time through a test API: `new_game{}`, `hold("forward", 1.5)`, `look_at()`, `interact()`, `type_text()`, `click_ui()`, `wait_until(fn)`, `expect()`, `screenshot()`. They cover:
   - each editor workflow
   - compile and run in every language
   - publish → deterministic reviews
   - Night-1 enter → boss → loot persists
   - a full storm night, save/load round-trip, language switch, touch-mode switch
   - **a scripted bot playthrough of the entire campaign**
2. **Replays.** Recorded input plus state hashes at checkpoints catch any non-determinism.
3. **Golden screenshots** (llvmpipe, perceptual tolerance) for key scenes: bedroom day/night, fire, water, fog, storm, KITE screen, entered cart.
4. **Cartridge conformance.** Every sample cart runs N frames without VM errors, and an audience bot can finish it.
5. **Doc-tests.** Every code block in every book (EN and DE) compiles and runs.
6. **Language fidelity** (weekly + whenever compilers change). Samples compile with gcc, CPython, chibi-scheme and GHC against `kite` stubs.
7. **Web E2E** with Playwright (headless Chromium, WebGL2). Checks:
   - the game boots to the title screen; keyboard play works
   - **mobile emulation switches to touch controls**
   - save survives a reload (IndexedDB)
   - **WebXR session start and frame loop work under IWER** (Meta's WebXR emulation runtime, MIT)

### 3.3 GitHub Actions (main branch only)

| Workflow | Trigger | Jobs |
|---|---|---|
| `ci.yml` | push to `main` | Build + unit tests on **Linux (gcc, clang), Windows (MSVC), macOS (arm64)** · coverage gates (C ≥95%, Lua ≥95%) · game tests + goldens (Linux/llvmpipe) · fuzz smoke · web build (emsdk) + Playwright · `openspec validate` · luacheck + clang-format · i18n completeness · doc-tests · license/asset-manifest check |
| `pages.yml` | after `ci.yml` succeeds on `main` | Build web → `actions/upload-pages-artifact` → `actions/deploy-pages`. **No `gh-pages` branch**, so main-only is preserved. Deploys the game, the books as HTML, the Lua API docs and the cart gallery. |
| `fidelity.yml` | weekly + compiler changes | Real-toolchain subset checks |
| `ci.yml` artifacts | every push to `main` | Desktop builds (binary + `data/`) for Windows/macOS; no tags or GitHub Releases |

- **Pages URL:** `https://makesgamessteve-hash.github.io/videogame/`. It goes at the very top of `README.md`.
- Because commits go straight to `main` (no PRs), a local **`tools/check.sh`** runs the same fast gates before every push, so `main` stays green.

### 3.4 OpenSpec

- **Setup.** Install `@fission-ai/openspec` and run `openspec init` with Claude Code selected. This creates `openspec/specs/` (the live specs) and `openspec/changes/` (proposals).
- **Capability specs**, one per area:
  - engine & platform: `engine-platform`, `vfs-mods`, `rendering`, `audio`, `scripting`, `i18n`, `save-system`
  - the KITE: `kite-vm`, `kite-lang-asm`, `kite-lang-python`, `kite-lang-c`, `kite-lang-scheme`, `kite-lang-haskell`, `cartridge-model`, `kite-os`
  - editors & content: `editor-code`, `editor-sprite`, `editor-voxel`, `editor-animator`, `editor-level`, `editor-music`, `editor-synth`, `editor-sfx`, `sample-library`, `asset-generators`, `books`
  - gameplay: `bedroom`, `first-person`, `game-entering`, `inventory-loot`, `audience-sim`, `economy`, `story-campaign`, `village`, `storm-director`, `combat`, `cart-sharing`
  - platforms & UX: `controls-touch`, `webxr`, `accessibility`
  - project: `testing`, `ci-cd`, `licensing`
- **Per change:**
  1. `/openspec-propose` writes `proposal.md`, the spec deltas, `design.md` and `tasks.md`.
  2. Implement with `/openspec-apply-change`.
  3. Tests + coverage ≥95% + CI green on all platforms.
  4. `/ponytail-review`.
  5. `/openspec-archive-change`.
  6. Commit and push to `main`.

### 3.5 Ponytail

- **Plugin setup.** Commit `.claude/settings.json` so that every Claude Code session in this repo automatically registers the **ponytail** marketplace (`DietrichGebert/ponytail`) and enables `ponytail@ponytail`.
- **Rules for other agents.** Ponytail's compact rules go into `AGENTS.md` (MIT, with attribution), next to the project rules.
- **In practice:**
  - Reuse before writing.
  - Platform/stdlib before dependencies.
  - The smallest code that works.
  - Shortcuts are marked `shortcut: <limit>, <when to upgrade>` and tracked with `/ponytail-debt`.
  - `/ponytail-review` runs on every change and `/ponytail-audit` at the end of every milestone.
- **Precedence.** Your explicit requirements win where they are stricter: ≥95% coverage beats ponytail's "one small test" minimum. Ponytail keeps the code small, which makes 95% cheaper to reach.

### 3.6 Licensing

- **Code:** `LICENSE` (MIT, already in the repo, keeps your copyright line).
- **Art, audio, books, fonts we make, generated library:** `LICENSE-ASSETS.md` (CC BY 4.0). Each asset category has a `CREDITS` manifest.
- **Generators:** the generator code is MIT and its *outputs* are CC BY 4.0.
- **Third-party code:** `THIRD_PARTY_NOTICES.md` (SDL3 zlib, Lua MIT, stb/cgltf/miniz/dr_wav MIT/PD, utest.h Unlicense, LuaCov MIT, glad).
- **CI check** fails if any file under `data/` is missing from a license manifest.

---

## 4. Milestones (vertical slice first)

Each milestone is a set of OpenSpec changes, every one ending with green CI and the coverage gates passing. Sizes are relative: S < M < L < XL.

### M0: Foundation (S)
- Repo skeleton, CMake presets, SDL3/Lua/stb vendoring, an empty window + clear color on all 4 platforms.
- OpenSpec init + `project` conventions. Ponytail plugin config + `AGENTS.md`/`CLAUDE.md`.
- Test harness (utest + gcovr, Lua runner + LuaCov), with coverage gates **on from day one**.
- `ci.yml` (4 platforms + web), `pages.yml`, the Pages link at the top of the README, `LICENSE-ASSETS.md`, `THIRD_PARTY_NOTICES.md`.
- **Done when:** a spinning low-res lit cube runs on the GitHub Page and CI is green on all targets.

### M1: Engine core (M)
- Platform layer (input: keyboard/mouse/gamepad/touch), fixed timestep, VFS + `data/` beside the binary + mod overlay, Lua host + bindings + hot reload.
- Headless mode, replay recorder, scenario-test API, offscreen GL tests.
- Basic forward renderer at 480×270, glTF loading, first-person controller, graybox bedroom, audio mixer + basic synth voice, i18n framework (EN/DE), save system.
- **Done when:** you can walk around a graybox bedroom on desktop, web and mobile touch, and the first scenario test runs.

### M2: Look & feel I (L)
- Deferred pipeline, PBR, cascaded + point shadows, SSAO, volumetric fog, particles (fire/smoke), water v1, post (bloom, tone mapping, dither option), day/night sky.
- Sprite billboards + animation, voxel greedy mesher + `.vox` + animated voxels.
- **Asset generator framework** (`bytestorm --tool generate`): textures (wood, wallpaper, brick, grass), furniture/room meshes, the procedural bedroom + house exterior.
- **Done when:** the procedural bedroom is lit at night by a desk lamp, monitor glow and a candle; golden screenshots are in place.

### M3: KITE-16 + Assembler + Python (XL)
- K16 VM (ISA, managed heap/GC, cycle and memory limits, `SYS` API: 2D drawing, input, sound, world), assembler, **Python subset compiler**, debugger, show-assembly.
- **Cartridge model v1** (grid world, entities, levels/loot/enemies/bosses, publishing checklist), rendered 2D on the monitor texture.
- KITE OS shell + Code editor (highlighting, errors EN/DE, snippets, touch keyboard).
- Fuzz targets.
- **Done when:** you sit at the desk, write Python, and play your 2D game on the monitor, and the Python samples pass the CPython fidelity check.

### M4: Creative tools I + sample library v1 (L)
- Sprite editor, Animator (sprites), Level editor (with "peek in 3D" stub), SFX editor, Synth v1, Music (piano roll), Library browser.
- Generators for sprites, animations, SFX, synth presets and music.
- Slice-size library (see §1.8) + 3 sample carts.
- **Done when:** a scenario test draws a sprite, places it as an enemy, adds a sound, and the cart runs.

### M5: Books & KITE-Net v1 (L)
- Book UI (page flip, search, *Try it*). Books: User Guide, Python, Assembler, Art, Music & Sound, Game Design, in **EN + DE**, with doc-tests.
- Publishing, **audience bots v1** (personalities, reviews, bug reports), coins, shop v1 (upgrades, packs, decor).
- **Done when:** a cart is published and deterministic reviews and coins arrive the next morning.

### M6: Entering games (L)
- **2D→3D projection** (walls, special tiles → lights/water/fog/fire, billboards/voxels, side-view corridors), first-person combat with the Patch Wand, cart callbacks in 3D, the **backpack** (loot crosses worlds), power-tier normalizer, Pixel the companion (hints).
- Night-1 lightning story beat, day/night cycle with bed.
- **Done when:** the Night-1 scenario test enters a cart, beats its boss, and the loot persists into another cart.

### M7: Village & storm → VERTICAL SLICE v0.1 (L)
- Procedural village (a first district: street + park), magic storm (aurora lightning, rain, puddles, rifts), **storm director** with difficulty budget, Glitchlings, one storm boss.
- Days 1–4 of the story in slice form.
- Touch controls polished, **basic WebXR** (walk, enter a game, fight).
- Release `v0.1` + Pages update.
- **Done when:** the full loop (code → publish → enter → storm → boss) plays on Win/Linux/Mac/Web/mobile/WebXR, the bot playthrough of the slice passes, and coverage is ≥95% for both C and Lua.

> **Checkpoint with you after M7:** play the slice, then adjust tone, difficulty, art direction and priorities before we scale up.

### M8: KITE Blocks (L)
- Block model (`.blocks` JSON), palette of about 40 blocks in 8 categories, and a drag-and-drop editor on the KITE (mouse, touch, gamepad cursor) with snapping, an EN/DE block text and a trash can.
- Compiler from Blocks to KITE Python, with a block↔line map for "Show me the Python", and errors shown on the block that caused them.
- *Pixel Garden* remade in Blocks, two more Blocks samples, a *KITE Blocks* book (EN + DE), day 1–2 story switched to Blocks, and Convert to Python.
- **Done when:** a kid can build and publish a small game without typing, and every Blocks sample's Python passes the CPython fidelity check.

### M9: C + Scheme (L)
- C-subset and Scheme-subset compilers, error messages EN/DE, books *KITE C* and *KITE Scheme* (EN + DE), sample carts, fidelity CI (gcc, chibi-scheme).

### M10: Haskell (XL, highest technical risk)
- HM type inference, ADTs/pattern matching, call-by-need thunks, Elm-style game architecture, book (EN + DE), GHC fidelity job.

### M11: Creative tools II + full library (L)
- Voxel editor + voxel animation, tracker view, Synth v2 (FM, effects), sprite→voxel extrusion, Level editor full "peek in 3D".
- **Full v1.0 library** (§1.8 targets), with a curation pass together with you.

### M12: Full campaign (XL)
- Days 1–9, all village districts (river/bridge, clock tower, square), NPCs and dialogue (EN/DE), Mo's challenges, the finale *Big Glitch*, festival + credits, sandbox/Storm Machine/New Game+, achievements, teacher/parent mode.

### M13: Sharing, mods, polish → v1.0 (L)
- Cart export/import, gallery on Pages (PR-moderated), example mod + modding guide + Lua API docs, full WebXR (VR keyboard, comfort options), accessibility pass, performance tiers, final translations review.
- v1.0 is a milestone on `main` (no tags or GitHub Releases).

### Part 2: the genre library (v2)

Decided with you (Dec 2026):
- The new games are **KITE carts**: readable and remixable like every sample.
- Big games opt into a stronger machine, the **KITE-32**. The KITE-16 stays the beginner machine and old carts are unchanged.
- 3D is **retro pseudo-3D** from chips built into the KITE-32.
- Each genre is a **solid demo**: one complete loop, 15-45 minutes of play.
- The games are spread over all six languages.
- **Mature content is allowed** (blood and gore where the genre calls for it), behind a Settings switch. There is still no online communication or data collection.
- Every game is original: its own name, characters, art and levels. Genres only, no recreations of existing games.

#### The KITE-32
A cart sets `"machine": "kite32"` in `cart.json`. Compared with the KITE-16 it has:

| | KITE-16 | KITE-32 |
|---|---|---|
| Screen | 240×135 | 320×180 (shown 1.5× on the KITE screen) |
| Colours | 32 | 64, and `pal(i, rgb)` can change any of them |
| CPU budget per frame | 400k instructions | 2M instructions |
| Buttons | 6 | 9 (adds C, D and START), plus the mouse (`mouse()`, `mousep()`) |
| Sprites | 16×16 cells | also `sspr` (any size, scaled), and multi-cell `spr(n, x, y, flip, w, h)` |
| Saves | none | `save(key, value)` / `load(key)`: JSON values kept per cart in the player's files |
| Texts | English in code | `tr(key)` reads the cart's `strings` (EN/DE) for the player's language |

- **Raycaster chip (`r3_…`)**, for 90s-style first-person games:
  - A grid map with textured walls, floors and ceilings taken from the sprite sheet.
  - Sliding doors, billboard sprites with a depth buffer, distance fog, looking up and down, and a jumping or crouching eye height.
  - A fast `r3_ray` for hitscan and line of sight.
- **Vector chip (`v3_…`)**, for space and flight games:
  - Meshes defined by the cart, a camera with yaw, pitch and roll, and flat shading with one light, using a z-buffer.
  - Wireframe mode, 3D lines (lasers) and points (stars).
- **Gore flag**: `GORE` is true unless the player switched it off in Settings. Games must check it before drawing blood.
- **Bindings**:
  - Python, Assembler (`SYS`) and Scheme call the new functions directly.
  - C gets prototypes in `kite.h`, where `SCREEN_W`/`SCREEN_H` are now runtime values.
  - The fidelity stubs know every new function.
  - Haskell games draw through data (shapes), so their KITE-32 shapes and input arrive with the Haskell tactics game in M15.

#### Milestones
- **M14: KITE-32 engine.**
  - The machine modes and every addition above, with both chips and their bindings in all languages.
  - KITE OS support (320×180 display, mouse, extra buttons, saves).
  - The gore switch in Settings, and the book *KITE-32* (EN/DE).
  - C and Lua tests for everything, at ≥95% coverage.
- **M15: Wave 1, seven genres.** Working names, all original:

  | Genre | Game | Language |
  |---|---|---|
  | Farming life sim | *Thistledown Farm* | Python |
  | Action RPG dungeon crawler | *Ashen Depths* | C |
  | First-person shooter | *Neon Siege* | C (raycaster) |
  | Sidescrolling platformer | *Rooftop Runner* | Scheme |
  | Squad tactics | *Iron Mercs* | Haskell |
  | 4X strategy | *Ages of Ember* | Python |
  | Space combat sim | *Starwing Patrol* | Python (vector chip) |

- **M16: Wave 2, Action and Thinking.**

  | Genre | Language |
  |---|---|
  | Shoot 'em up | Assembler |
  | Beat 'em up | C |
  | Racing (pseudo-3D road) | C |
  | Fighting | Python |
  | Puzzle | Blocks |
  | Tower defense | Scheme |
  | City builder | Python |
  | Roguelike | Haskell |

- **M17: Wave 3, Story and Other.**

  | Genre | Language |
  |---|---|
  | Point-and-click adventure | Python |
  | Turn-based RPG | C |
  | Visual novel | Blocks |
  | Rhythm | Assembler |
  | Sports | C |
  | Survival and crafting | Python |
  | Stealth | Haskell |

Every game ships with:
- EN/DE strings;
- a cart test that boots it and lets a scripted bot play through its main loop;
- the fidelity check for its language;
- an entry in the library list.

---

## 5. Risks & mitigations

| Risk | Mitigation |
|---|---|
| **Very large scope:** 5 compilers (incl. a lazy, type-inferred Haskell), realistic renderer, 9 editors, bilingual books, big library | Vertical slice first with a checkpoint. Shared VM, debugger and timeline instead of 5× duplication. Ponytail minimalism. Haskell scheduled late, and if it threatens the schedule I come back to you rather than silently cutting fidelity. |
| 95% coverage in a graphics-heavy game | Engine as a library, pure logic separated from GL, real GL tests on llvmpipe, gates from day one (never retrofitted) |
| WebXR isn't supported by SDL3 | Own small JS bridge (`navigator.xr`, `XRWebGLLayer`, an XR-driven frame loop calling into C), tested with IWER. Low per-eye resolution keeps Quest-class headsets fast. |
| WebGL2 / macOS GL 4.1 limits | Baseline GL 3.3 / ES 3.0 everywhere, no compute shaders, RGBA8 fallbacks if float render targets are missing |
| GitHub Pages: no COOP/COEP, size | Single-threaded design, lazy data packs, compressed assets, initial download budget **≤ 30 MB** |
| Procedural art can look "samey" | Strong low-res art direction (it hides generator artifacts), template + seed curation, a curation pass with you, hand-polish later |
| Determinism differs between platforms | Fixed timestep, own VM math, per-platform replay hashes only where unavoidable |
| Audience (kids for v1; mature content allowed in the v2 genre games, behind the gore switch) | No online communication or data collection, file-based sharing, moderated gallery, photosensitivity option, readable fonts, gentle failure, teacher mode |
| Commits straight to `main` | Local `tools/check.sh` gate before every push. Small, always-green commits. |
| Unsigned macOS builds trigger Gatekeeper warnings | Documented "right-click → Open". Signing/notarization needs an Apple developer account (out of scope unless you have one). |

---

## 6. Assumptions I made (tell me if any are wrong)

1. Working title **Byte Storm**, computer **KITE-16**, village **Willowbrook/Weidenbach**, pet **Pixel**, grandparent **Grandma Ada**, friend **Mo**. All are placeholders.
2. The protagonist is a kid whose **name and pronouns the player chooses**. They are seen through their hands and sleeves, their reflection, and their shadow.
3. Internal resolution 480×270 by default (320×180 / 640×360 selectable).
4. Story language order: Blocks → Python → Assembler → C → Scheme → Haskell. In sandbox/teacher mode everything is available.
5. The music editor ships the **piano roll first**; the tracker view comes in M11.
6. The KITE game display is 256×144, and the OS/editors run at 640×360 for readable code.
7. The bot audience, economy and sharing are fully offline. There are no servers or accounts.
8. No Python or Node dependency at *runtime*. Asset generators run through the engine's own `--tool` mode in Lua. CI uses Python (gcovr) and Node (Playwright, OpenSpec) as dev tools only.

---

## 7. What I need from you to start

1. **Approval of this plan.** Edits welcome: answer per section or just say "approved".
2. **Branch.** You asked for `main` only. This session's tooling created a branch `claude/cool-bell-e8wvk4` on GitHub. With your OK I will **commit directly to `main` and delete that branch**.
3. **GitHub Pages.** In the repo settings, set *Pages → Build and deployment → Source* to **GitHub Actions**. My tools can't change that setting. I'll put the link at the top of the README in M0.
4. **Approval cadence.** Choose one:
   - **(a)** I work through milestones on my own and stop at the M7 checkpoint *(recommended)*.
   - **(b)** I stop for your OK at the end of every milestone.
