# Modding Byte Storm

A mod is a folder. Put it into `mods/` next to `data/` (or start the game with `--mods <folder>`), and every file in it is laid over `data/core/`. Mods load in alphabetical order, and later mods win.

The example mod is in [`docs/example-mods/hello_mod`](example-mods/hello_mod). Try it:

```bash
./build/debug/bytestorm --mods docs/example-mods
```

## What a mod can do

| You want to… | Put this in your mod |
|---|---|
| Add a cart | `carts/<id>/cart.json` plus its code, levels and `sprites.png`, like the sample carts |
| Add a book | `books/en/<n>_<name>.md` and `books/de/<n>_<name>.md` (the number sorts it on the shelf) |
| Add or change texts | `i18n/en-<mod>.lua` and `i18n/de-<mod>.lua`, each `return { ["key"] = "text" }`. These files only hold strings; no code runs. |
| Add library assets | `library/sprites/…`, `library/voxels/<name>.vox`, `library/songs/<name>.json`, `library/sounds.json` |
| Change how the game works | Replace a script, e.g. `scripts/storm/director.lua`. See the [Lua API](lua-api.md). |

Folders such as `carts/` and `books/` are merged from all mods, so your carts appear next to the samples. A file with the same path as a game file replaces it. Replace a whole script only when you have to, because game updates will not reach your copy.

## Rules for mods that you share

- Everything is for kids. Keep it gentle: no gore, and nothing scary for the youngest players.
- Mods must not talk to the internet or collect anything about the player.
- Every text needs English and German.
- Say under which licence your files are. Byte Storm's own code is MIT and its assets are CC BY 4.0.

## Checking your mod

The example mod has its own test, `tests/mod/test_example_mod.lua`, run by `ctest` as `example_mod`. Copy it for your mod and run:

```bash
./build/debug/bytestorm --headless --data data --mods <your-mods-folder> --test tests/mod
```

## Sharing single carts instead

You don't need a mod for one game. In the KITE, open **KITE-Net → Share → Export this cart**. You get a `.kitecart` file that anyone can import, and you can send it to the [gallery](../gallery/README.md).
