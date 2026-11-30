-- The campaign: nine days. Each day has a call (Grandma Ada or Mo), a few tasks that the KITE
-- notices by itself (events), and what happens at night. Texts live in the i18n files under
-- "day<N>.call" and "task.<id>".
return {
  days = {
    { call = "grandma", tasks = { { id = "open_garden", event = "opened:garden_blocks" }, { id = "run", event = "ran" },
                                  { id = "publish", event = "published" } }, night = { kind = "lightning" } },
    { call = "mo", tasks = { { id = "python_view", event = "python_view" }, { id = "level_edit", event = "edited:level" } },
      night = { kind = "sample" } },
    { call = "grandma", tasks = { { id = "enemy_ai", event = "ran_lang:python" }, { id = "sound", event = "edited:sound" },
                                  { id = "shop", event = "bought" } }, night = { kind = "own" } },
    { call = "grandma", tasks = { { id = "music", event = "edited:music" }, { id = "boot_fix", event = "boot_fixed" } },
      night = { kind = "storm", district = "street" } },
    { call = "grandma", tasks = { { id = "c_notes", event = "ran_lang:c" }, { id = "art", event = "edited:art" } },
      night = { kind = "storm", district = "park" } },
    { call = "mo", tasks = { { id = "scheme_tree", event = "ran:fractal_forest" }, { id = "voxel", event = "edited:voxel" } },
      night = { kind = "storm", district = "river" } },
    { call = "grandma", tasks = { { id = "haskell_clock", event = "ran:clock_tower" } },
      night = { kind = "storm", district = "tower" } },
    { call = "mo", tasks = { { id = "shield", event = "published" }, { id = "own_world", event = "won_game" } },
      night = { kind = "finale" } },
    { call = "grandma", tasks = { { id = "festival", event = "festival" } }, night = { kind = "festival" } },
  },

  -- Mo's coding challenges: optional, any day, with a reward in coins.
  challenges = {
    { id = "three_langs", events = { "ran_lang:blocks", "ran_lang:python", "ran_lang:c" }, coins = 20 },
    { id = "all_langs", events = { "ran_lang:blocks", "ran_lang:python", "ran_lang:asm", "ran_lang:c", "ran_lang:scheme", "ran_lang:haskell" }, coins = 60 },
    { id = "remix", events = { "saved" }, coins = 10 },
    { id = "artist", events = { "edited:art", "edited:anim" }, coins = 15 },
    { id = "sculptor", events = { "edited:voxel" }, coins = 15 },
    { id = "composer", events = { "edited:music", "edited:sound" }, coins = 15 },
    { id = "librarian", events = { "edited:library" }, coins = 10 },
    { id = "hero", events = { "won_game" }, coins = 25 },
  },

  -- Achievements: shown on the trophy shelf in the Messages app.
  achievements = {
    { id = "first_run", events = { "ran" } },
    { id = "first_publish", events = { "published" } },
    { id = "blocks", events = { "ran_lang:blocks" } },
    { id = "python", events = { "ran_lang:python" } },
    { id = "assembler", events = { "ran_lang:asm" } },
    { id = "c", events = { "ran_lang:c" } },
    { id = "scheme", events = { "ran_lang:scheme" } },
    { id = "haskell", events = { "ran_lang:haskell" } },
    { id = "polyglot", events = { "ran_lang:blocks", "ran_lang:python", "ran_lang:asm", "ran_lang:c", "ran_lang:scheme", "ran_lang:haskell" } },
    { id = "pixel_artist", events = { "edited:art" } },
    { id = "sculptor", events = { "edited:voxel" } },
    { id = "composer", events = { "edited:music" } },
    { id = "level_designer", events = { "edited:level" } },
    { id = "lightning", events = { "night:lightning" } },
    { id = "storm_chaser", events = { "storm_won:street" } },
    { id = "all_districts", events = { "storm_won:street", "storm_won:park", "storm_won:river", "storm_won:tower" } },
    { id = "big_glitch", events = { "storm_won:square" } },
    { id = "festival", events = { "festival" } },
    { id = "bookworm", events = { "read_book" } },
    { id = "new_game_plus", events = { "new_game_plus" } },
  },
}
