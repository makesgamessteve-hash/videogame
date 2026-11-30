-- Sound effects and synth instruments for the sample library, made from seeded families.
local noise = require("lib.noise")
local snd = {}

local FAMILIES = {
  jump    = { wave = "square", freq = { 250, 400 }, slide = { 300, 900 }, dur = { 0.08, 0.16 } },
  coin    = { wave = "square", freq = { 800, 1300 }, slide = { 0, 600 }, dur = { 0.05, 0.12 } },
  laser   = { wave = "saw", freq = { 900, 1600 }, slide = { -3000, -1200 }, dur = { 0.08, 0.2 } },
  boom    = { wave = "noise", freq = { 60, 200 }, slide = { -200, 0 }, dur = { 0.2, 0.5 } },
  hurt    = { wave = "square", freq = { 150, 300 }, slide = { -600, -200 }, dur = { 0.08, 0.15 } },
  power   = { wave = "triangle", freq = { 300, 500 }, slide = { 500, 1500 }, dur = { 0.25, 0.5 } },
  blip    = { wave = "sine", freq = { 500, 1000 }, slide = { 0, 0 }, dur = { 0.03, 0.07 } },
  step    = { wave = "noise", freq = { 300, 900 }, slide = { 0, 0 }, dur = { 0.02, 0.05 } },
  click   = { wave = "square", freq = { 1500, 2500 }, slide = { 0, 0 }, dur = { 0.01, 0.03 } },
  magic   = { wave = "sine", freq = { 600, 900 }, slide = { 800, 2400 }, dur = { 0.3, 0.6 }, fm = { 2, 3 }, fmdepth = { 0.3, 1 } },
  splash  = { wave = "noise", freq = { 400, 1200 }, slide = { -800, -200 }, dur = { 0.15, 0.35 } },
  whoosh  = { wave = "noise", freq = { 100, 300 }, slide = { 200, 900 }, dur = { 0.2, 0.4 } },
}
snd.family_names = { "jump", "coin", "laser", "boom", "hurt", "power", "blip", "step", "click", "magic", "splash", "whoosh" }

-- One effect of a family; `r` is a random function in 0..1.
function snd.make(family, r)
  local f = FAMILIES[family]
  local function pick(range) return math.floor((range[1] + (range[2] - range[1]) * r()) * 1000 + 0.5) / 1000 end
  local e = { wave = f.wave, freq = pick(f.freq), slide = pick(f.slide), dur = pick(f.dur), vol = 0.3,
              a = 0.005, d = 0.05, s = 0.6, r = 0.08, duty = family == "coin" and 0.25 or 0.5 }
  if f.fm then e.fm, e.fmdepth, e.reverb = pick(f.fm), pick(f.fmdepth), 0.3 end
  return e
end

function snd.effects(seed)
  local r, out = noise.rng(seed), {}
  for _, fam in ipairs(snd.family_names) do
    for i = 1, 25 do out[fam .. "_" .. i] = snd.make(fam, r) end
  end
  return out
end

-- Twenty instruments: {wave, a, d, s, r, duty, vol}.
snd.instruments = {
  lead = { "square", 0.01, 0.1, 0.6, 0.1, 0.5, 0.22 }, lead_thin = { "square", 0.01, 0.1, 0.5, 0.1, 0.125, 0.2 },
  bass = { "triangle", 0.005, 0.15, 0.7, 0.08, 0.5, 0.35 }, sub_bass = { "sine", 0.01, 0.2, 0.8, 0.1, 0.5, 0.4 },
  pad = { "triangle", 0.3, 0.3, 0.7, 0.5, 0.5, 0.18 }, soft_pad = { "sine", 0.4, 0.4, 0.8, 0.6, 0.5, 0.18 },
  pluck = { "square", 0.002, 0.12, 0.0, 0.05, 0.25, 0.25 }, harp = { "triangle", 0.002, 0.3, 0.0, 0.2, 0.5, 0.3 },
  bell = { "sine", 0.002, 0.6, 0.1, 0.4, 0.5, 0.3 }, organ = { "square", 0.02, 0.05, 0.9, 0.05, 0.5, 0.16 },
  brass = { "saw", 0.04, 0.1, 0.7, 0.1, 0.5, 0.16 }, strings = { "saw", 0.2, 0.2, 0.8, 0.3, 0.5, 0.12 },
  flute = { "sine", 0.06, 0.1, 0.8, 0.1, 0.5, 0.25 }, chip = { "square", 0.001, 0.05, 0.4, 0.02, 0.5, 0.2 },
  kick = { "sine", 0.001, 0.12, 0.0, 0.05, 0.5, 0.5 }, snare = { "noise", 0.001, 0.1, 0.0, 0.05, 0.5, 0.3 },
  hat = { "noise", 0.001, 0.03, 0.0, 0.02, 0.5, 0.15 }, tom = { "triangle", 0.001, 0.2, 0.0, 0.1, 0.5, 0.4 },
  zap = { "saw", 0.001, 0.08, 0.2, 0.05, 0.5, 0.15 }, choir = { "triangle", 0.25, 0.2, 0.9, 0.4, 0.5, 0.15 },
}

function snd.instrument(name)
  local i = snd.instruments[name]
  return { wave = i[1], a = i[2], d = i[3], s = i[4], r = i[5], duty = i[6], vol = i[7] }
end

-- Synth v2 variations of every instrument: the library's presets.
snd.variants = {
  bright = { cutoff = 0, fm = 3, fmdepth = 0.15 }, soft = { cutoff = 0.6 }, fm = { fm = 2, fmdepth = 0.8 },
  echo = { delay = 0.35 }, hall = { reverb = 0.5 }, crunch = { crush = 4 }, vibe = { lfo = 5.5, lfodepth = 0.3 },
}
function snd.presets()
  local out = {}
  for name in pairs(snd.instruments) do
    out[name] = snd.instrument(name)
    for vname, v in pairs(snd.variants) do
      local p = snd.instrument(name)
      for k, val in pairs(v) do p[k] = val end
      out[name .. "_" .. vname] = p
    end
  end
  return out
end

return snd
