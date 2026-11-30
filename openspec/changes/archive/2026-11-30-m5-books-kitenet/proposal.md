# Proposal

## Why
Kids need help to learn and a reason to keep making games. M5 adds Grandma Ada's books (the computer's online help, searchable, in English and German, with runnable examples) and KITE-Net: publish a game, let a virtual audience play it overnight, read their reviews, earn coins and spend them.

## What Changes
- Books: six books (User Guide, KITE Python, KITE Assembler, Pixels/Voxels/Animation, Music and Sound, Game Design) in English and German as Markdown in `data/core/books/<lang>/`; reader with shelf, two-page spreads, full-text search (umlaut-aware), and "Try it" buttons that open an example in the KITE-16 as a playground.
- Doc-tests: every code example in every book must compile, run and fit the page.
- Progress save: day, coins, followers, published games, owned items.
- KITE-Net app: publish (with the checklist), my games (stars, plays, reviews, bug reports), shop.
- Audience: five bot personalities (explorer, speedrunner, collector, fighter, casual) really play the cart headlessly in their own KITE-16; outcomes become stars, kid-friendly reviews and bug reports with line numbers, plus coins and followers.
- Day cycle: going to bed runs the night (audience simulation with a progress screen) and wakes you on the next day with your reviews.
- Shop: library packs (8 themes locked until bought), 16 extra colours for Art, decorations (plant, lava lamp, fairy lights) that appear and light the bedroom; posters of published games on the wall.

## Capabilities
### New Capabilities
- `books`: the in-room help books, their search and runnable examples.
- `kitenet`: publishing, the simulated audience, reviews, coins and the shop.
- `day-cycle`: sleeping, the night's processing and the next morning.

### Modified Capabilities

## Impact
`data/core/books/**`, `scripts/books/*`, `scripts/net/*`, `scripts/progress.lua`, `kite/apps/net.lua`, changes to `main.lua`, `kite/os.lua`, library and sprite apps, `kit.py` (death counter).
