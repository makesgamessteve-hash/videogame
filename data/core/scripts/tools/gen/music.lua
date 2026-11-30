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
