# Design

## Events, not checklists
The KITE reports what the player does as event strings, from KITE OS, KITE-Net, the shop, the reader, the inside view and the storm. `story.event(name)` does all the bookkeeping:
- It records `name`. For a name like `ran:fractal_forest`, it also records the base `ran`.
- It ticks off today's tasks, Mo's challenges (and pays their coins) and trophies.
- It returns the new items and calls `story.on_new`, which `main.lua` uses for the notes.

Tasks never block the story: every night comes, whatever the player did by day. Kids are never stuck.

## Nights
`story.tonight()` returns today's night, or nil once that night has been lived (`nights[tostring(day)]`). Keys are strings because the save is JSON.

The bed dispatches on the kind of night:
- **lightning / sample / own / finale:** the dream transition, then `game.enter(cart, code, kind)`. `leave_inside` decides what happens next from the kind.
- **storm:** `game.storm(district)`, then go outside.
- **festival:** the credits mode.

shortcut: the finale plays your newest published game instead of stitching levels from all of them, because different carts' tiles mean different things.

## Districts
`village.districts[name]` holds the rifts, the start position (Pixel brings you there) and hazards.
- `outside.start(storm, level, district)` picks them.
- Glitchlings head for the district's start instead of your front door.
- **Park:** lava rectangles cost one heart, at most once per second.
- **River:** the water rises from 0.05 to 0.5 m during the night. The river's colliders leave only the bridge open.
- **Square:** the plan's boss becomes the Big Glitch (30 hp, size 4.5). It keeps the look of a real boss from your games.

## Teacher mode
The Grown-ups tab asks a times-table question before it shows anything. Teacher mode:
- lets you enter games from day 1;
- allows any day (that day's night comes again);
- needs no coins.

It never adds online features.
