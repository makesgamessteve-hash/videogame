# Proposal

## Why
The v0.1 slice ended after the first storm ("to be continued"). v1.0 needs the whole story: nine days that teach every language and tool, storms in every part of Willowbrook, a finale and a festival. After that, the game becomes a sandbox.

## What Changes
- **Campaign data** (`story/campaign.lua`): nine days. Each day has a call from Grandma Ada or Mo, tasks, and a night.
  - The KITE notices tasks by itself through events such as `ran`, `published` and `edited:music`. Players never fill in a checklist.
  - Mo's optional coding challenges give coins.
  - 20 trophies.
- **Nights**, in order:
  1. Lightning.
  2. A dream into a sample game.
  3. A dream into your own newest game.
  4. Storms in the street, park, river and clock tower (one per night).
  5. The finale: your newest game, then the Big Glitch on the square.
  6. The festival, with fireworks and credits that list your games.
- **After the festival:**
  - A sandbox.
  - New Game+, which keeps carts, coins and trophies.
  - A Storm Machine that replays any district's storm.
- **Village districts:**
  - The park, with glowing tiles that sting.
  - The river, with a bridge, and water that rises during the storm.
  - The clock tower, with a clock face.
  - The square, with a fountain and a big screen.
  - The village grows to 64 × 52 m.
- **Neighbours:** Mo, Baker Bea, Gardener Gus, Fisher Finn, Clock keeper Clara and Mayor May. Each says three different lines as the story goes on.
- **KITE Messages app:** today's call and tasks, challenges, the trophy shelf, New Game+ and the Storm Machine.
  - A **Grown-ups** tab, behind a maths question, turns on teacher mode and lets you pick any day.
- **`kite_boot` cart:** the KITE's own boot screen, in assembler, has a bug. A loop never calls FRAME. Fixing it is the day 4 task.
- **Notes:** finished tasks, challenges and trophies show up on the HUD and on the KITE status bar.
- **Cart list paging:** the cartridge list now holds 31 carts, so it pages.

## Impact
- Code: `story.lua`, `story/campaign.lua`, `world/village.lua`, `storm/outside.lua`, `main.lua`, `kite/os.lua`, `kite/apps/messages.lua`, `net/night.lua`, `net/shop.lua`.
- Data: `carts/kite_boot`; EN/DE strings.
- Save format: `story` gains `events`, `done`, `challenges`, `achievements` and `nights` (string keys). Old saves keep working.
