-- A tiny rule-based composer for the sample library: chord progressions, a melody that walks the
-- scale, a bass on the chord roots and a drum pattern. Songs are 4 bars of 16 steps.
local noise = require("lib.noise")
local music = {}

local SCALES = { major = { 0, 2, 4, 5, 7, 9, 11 }, minor = { 0, 2, 3, 5, 7, 8, 10 }, pent = { 0, 2, 4, 7, 9 } }

music.songs = {
  { name = "sunny_garden", bpm = 120, root = 60, scale = "major", prog = { 1, 5, 6, 4 }, lead = "lead", seed = 11 },
  { name = "dungeon_walk", bpm = 96, root = 57, scale = "minor", prog = { 1, 6, 7, 5 }, lead = "pluck", seed = 22 },
  { name = "space_drift", bpm = 84, root = 55, scale = "pent", prog = { 1, 4, 2, 5 }, lead = "bell", seed = 33 },
  { name = "boss_battle", bpm = 150, root = 52, scale = "minor", prog = { 1, 1, 6, 7 }, lead = "brass", seed = 44 },
  { name = "victory", bpm = 132, root = 62, scale = "major", prog = { 1, 4, 5, 1 }, lead = "chip", seed = 55 },
}

-- Fifty songs: the five originals plus one per theme and mood.
local MOODS = {
  explore = { bpm = { 108, 126 }, scale = "major", progs = { { 1, 5, 6, 4 }, { 1, 4, 5, 4 } }, leads = { "lead", "flute", "pluck_bright" } },
  battle = { bpm = { 138, 160 }, scale = "minor", progs = { { 1, 6, 7, 5 }, { 1, 7, 6, 7 } }, leads = { "brass", "lead_crunch", "zap" } },
  boss = { bpm = { 150, 172 }, scale = "minor", progs = { { 1, 1, 6, 7 }, { 1, 2, 1, 7 } }, leads = { "brass_fm", "strings", "organ" } },
  calm = { bpm = { 78, 94 }, scale = "pent", progs = { { 1, 4, 2, 5 }, { 1, 3, 4, 2 } }, leads = { "bell_hall", "soft_pad", "harp_echo" } },
  victory = { bpm = { 124, 140 }, scale = "major", progs = { { 1, 4, 5, 1 }, { 4, 5, 1, 1 } }, leads = { "chip", "lead_bright", "bell" } },
}
local MOOD_ORDER = { "explore", "battle", "boss", "calm", "victory" }
local THEMES = { "dungeon", "forest", "space", "ocean", "candy", "city", "spooky", "desert", "ice", "volcano" }
for t, theme in ipairs(THEMES) do
  for m, mood in ipairs(MOOD_ORDER) do
    local name = theme .. "_" .. mood
    local spec = MOODS[mood]
    local seed = 100 + t * 10 + m
    if not (theme == "dungeon" and mood == "explore") and #music.songs < 50 then
      music.songs[#music.songs + 1] = {
        name = name, bpm = spec.bpm[1] + (seed * 7) % (spec.bpm[2] - spec.bpm[1] + 1), root = 52 + (t * 5) % 12,
        scale = spec.scale, prog = spec.progs[(t % 2) + 1], lead = spec.leads[(t + m) % #spec.leads + 1], seed = seed }
    end
  end
end

local function degree(scale, d)
  local s = SCALES[scale]
  local octave = (d - 1) // #s
  return s[(d - 1) % #s + 1] + 12 * octave
end

function music.compose(spec)
  local r = noise.rng(spec.seed)
  local lead, bass, drums = {}, {}, {}
  local pos = 8
  for bar = 0, 3 do
    local chord = spec.prog[bar + 1]
    bass[#bass + 1] = { bar * 16, spec.root - 12 + degree(spec.scale, chord), 4 }
    bass[#bass + 1] = { bar * 16 + 8, spec.root - 12 + degree(spec.scale, chord), 4 }
    for step = 0, 15, 2 do
      if r() < 0.75 then
        pos = math.max(1, math.min(14, pos + math.floor(r() * 5) - 2))
        if step == 0 then pos = chord + 7 end -- land on the chord at the start of a bar
        lead[#lead + 1] = { bar * 16 + step, spec.root + degree(spec.scale, pos), r() < 0.3 and 2 or 1 }
      end
    end
    for step = 0, 15, 4 do drums[#drums + 1] = { bar * 16 + step, step % 8 == 0 and 36 or 38, 1 } end
  end
  return { bpm = spec.bpm, steps = 64, tracks = {
    { instrument = spec.lead, notes = lead }, { instrument = "bass", notes = bass },
    { instrument = "kick", notes = drums } } }
end

return music
