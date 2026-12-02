# Design

## Carts, not engine modes
- Every genre game is an ordinary KITE-32 cart in a KITE language, so players can open it, read it and change it.
- The engine only gains general features:
  - chips;
  - buttons, mouse and saves;
  - language features.
- It never gains game-specific code.

## Budget-friendly games
- KITE-32 programs get 2M instructions per frame.
- Long work is spread over frames:
  - Ages of Ember makes its world in eight steps.
  - Its rivals move one unit per frame, so the player can watch them.
  - Pathfinding uses an occupancy map built once per search, not a scan of every unit.

## Pure Haskell games
- Iron Mercs is one pure value. `appStep pad game` returns the next game; `appDraw game` returns shapes.
- `Label key extra` draws the cart's own EN/DE text through `tr`, so Haskell code never holds translations.
- `Gore` shapes are dropped by the glue when `GORE` is off.

## Bots as tests
- Each game has a bot in `tests/genres/` that plays it the way a person would, by pressing buttons or clicking.
- The bot reads the cart's globals to decide.
- A test passes only if the bot finishes the game, for example:
  - wins the last mission;
  - beats the boss;
  - builds the Spire.

  That proves each game can be completed and keeps the game working as it changes.

## Saves
- The host writes `_save` to JSON through Lua tables, where an empty list and an empty dict look the same.
- Empty KITE lists now carry a `json.array` metatable, and `json.lua` writes such tables as `[]`.
