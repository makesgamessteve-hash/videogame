# Proposal

## Why
Wave 3 completes the genre library with story games and other genres.

## What Changes
Seven original KITE-32 genre carts. Each one comes with:
- art drawn by a script;
- EN/DE strings;
- a saved best result or progress;
- blood only while `GORE` is on;
- a bot test that finishes it.

| Cart | Genre | Language |
|---|---|---|
| Hollow Lantern | point-and-click adventure | Python |
| Wrenhaven Letters | visual novel | Blocks |
| Shardbound | turn-based RPG | C |
| Pitch Rush | sports (five-a-side football) | C |
| Beat Forge | rhythm | Assembler |
| Shadow Ledger | stealth | Haskell |
| Frostfall | survival and crafting | Python |

Language additions arrive only where a game needs them, each with tests.

## Impact
- New:
  - `data/core/carts/<seven carts>/`
  - `scripts/tools/art/<carts>.lua`
  - `tests/genres/test_<cart>.lua` and the bots
- Small language or host changes, each with its own tests and spec delta.
