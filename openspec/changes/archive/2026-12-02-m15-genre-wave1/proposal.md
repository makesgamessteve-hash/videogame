# Proposal

## Why
The player asked for many different genres in the library. Wave 1 adds the seven genres they named first. Each one is a solid demo of 15–45 minutes, running on the KITE-32 and written in a KITE language.

## What Changes
- **Seven genre carts**, each with:
  - Original pixel art, drawn by `scripts/tools/art/<cart>.lua`.
  - EN/DE strings in its `cart.json`.
  - A best score or progress kept with `save`.

  | Cart | Genre | Language | What it is |
  |---|---|---|---|
  | Thistledown Farm | farming life | Python | A 14-day season with crops, animals, fishing and a neighbour. |
  | Ashen Depths | action RPG | C | Generated floors, loot and the Ash King. |
  | Neon Siege | first-person shooter | C, raycaster | Three maps and the Warden. |
  | Rooftop Runner | platformer | Scheme | Four generated runs. |
  | Iron Mercs | squad tactics | Haskell | Four turn-based missions. |
  | Ages of Ember | 4X strategy | Python | Cities, research and two rival peoples; win by conquest or the Ember Spire. |
  | Starwing Patrol | space combat | Python, vector chip | Five missions. |

- **Mature content:** blood and gore are drawn only while `GORE` is on.
- **Language upgrades the games needed:**
  - KITE C: variadic prototypes in `kite.h`.
  - KITE C: `s[i]` on strings.
  - KITE Python: `dict.pop`.
  - KITE Haskell: an app mode for the KITE-32 (`appStart`, `appStep`, `appDraw`, `appBest`) with new shapes.
  - KITE Haskell: constructors with up to 16 fields.
- **Saves keep empty lists as lists.**

## Impact
- New:
  - `data/core/carts/<seven carts>/`
  - `data/core/scripts/tools/art/<carts>.lua`
  - `tests/genres/` (bots and the `genre_games` test)
- Changed:
  - `src/kite/cc.c`, `haskell.c`, `hbuiltins.c`, `builtins.c`
  - `src/script/api_kite.c`
  - `data/core/kite/` (Prelude, glue, `kite.h`)
  - `scripts/lib/json.lua`
