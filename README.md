# ▶ [Play Byte Storm in your browser](https://makesgamessteve-hash.github.io/videogame/)

**Byte Storm** *(working title)* is a first-person retro-3D game about a kid who makes video games
on **KITE-16**, a friendly fantasy computer. One stormy night lightning strikes, and you can step
*into* your own games. A few nights later a colorful magic storm spills enemies, loot and bosses
from those games into your village.

- Program real (safe) subsets of **Python, C, Scheme, Haskell** and **KITE Assembler**
- Draw sprites and voxels, animate them, compose music with a synthesizer, design sound effects
- Publish games to a simulated audience, earn coins, and fight what you created
- Runs on Windows, Linux, macOS, the web (with touch controls on phones) and WebXR
- English and German

> Status: **v0.1 vertical slice**: code a game, publish it, step inside it, and fight its
> Glitchlings when the storm reaches the village on day 4. Windows and macOS builds are attached to
> the latest [CI run](https://github.com/makesgamessteve-hash/videogame/actions/workflows/ci.yml) (sign in to download), or build from
> source below. In the browser, a VR headset
> gets an **Enter VR** button. See the [plan](docs/PLAN.md).

## Build

Requirements: CMake ≥ 3.24, a C17 compiler, Ninja (recommended). SDL3 is downloaded automatically.

```bash
cmake --preset debug
```

```bash
cmake --build --preset debug
```

```bash
./build/debug/bytestorm
```

Web build (needs the [Emscripten SDK](https://emscripten.org/) activated):

```bash
cmake --preset web && cmake --build --preset web
```

Run every quality gate (tests, ≥95% C and Lua coverage, spec validation) before pushing:

```bash
./tools/check.sh
```

## Layout

| Path | What |
|---|---|
| `src/` | C engine (SDL3 + OpenGL 3.3 / WebGL2) |
| `data/core/` | Everything the game loads at runtime: Lua scripts, shaders, art, audio, books |
| `mods/` | Drop a folder here to override any file in `data/core/` |
| `tests/` | C unit tests, Lua tests, web end-to-end tests |
| `openspec/` | Specs and change proposals ([OpenSpec](https://github.com/Fission-AI/OpenSpec)) |
| `docs/` | Plan and developer documentation |

## License

- Code: [MIT](LICENSE)
- Art, audio, text and other assets in `data/`: [CC BY 4.0](LICENSE-ASSETS.md)
- Third-party components: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)
