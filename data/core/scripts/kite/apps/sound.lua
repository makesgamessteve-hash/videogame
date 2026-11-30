-- Sound editor: sound effects (one-shot tones with a pitch slide) and synth instruments
-- (envelope + waveform) used by the music editor.
local ui = require("kite.ui")
local seq = require("audio.sequencer")
local gen = require("tools.gen.sounds")
local app = { tab = "sounds" }

local WAVES = { "square", "saw", "triangle", "sine", "noise" }
-- Synth v2: FM, vibrato (lfo), low-pass (cutoff), bitcrusher (crush) and the echo/reverb sends
local SYNTH = { { "fm", 0, 8 }, { "fmdepth", 0, 2 }, { "lfo", 0, 10 }, { "lfodepth", 0, 2 }, { "cutoff", 0, 1 },
                { "crush", 0, 12 }, { "delay", 0, 1 }, { "reverb", 0, 1 } }
local PARAMS = {
  sounds = { { "freq", 40, 2000 }, { "slide", -3000, 3000 }, { "dur", 0.02, 1 }, { "vol", 0, 1 },
             { "a", 0, 0.5 }, { "d", 0, 0.5 }, { "s", 0, 1 }, { "r", 0, 1 }, { "duty", 0.05, 0.95 },
             SYNTH[1], SYNTH[2], SYNTH[6], SYNTH[7], SYNTH[8] },
  instruments = { { "vol", 0, 1 }, { "a", 0, 1 }, { "d", 0, 1 }, { "s", 0, 1 }, { "r", 0, 1 }, { "duty", 0.05, 0.95 },
                  table.unpack(SYNTH) },
}
local ROW = 13

function app.open(c)
  app.cart = c
  c.info.sounds = c.info.sounds or {}
  c.info.instruments = c.info.instruments or {}
  app.selected = app.selected or 1
  app.family = app.family or 0
  app.rng = app.rng or require("lib.noise").rng(bs.frames() + 7)
end

local function store() return app.cart.info[app.tab] end
local function names() return ui.sorted_keys(store()) end
local function current() return store()[names()[app.selected]] end

function app.play()
  local s = current()
  if not s then return end
  if app.tab == "sounds" then
    bs.tone({ wave = s.wave, freq = s.freq, dur = s.dur, vol = s.vol, slide = s.slide, a = s.a, d = s.d, s = s.s, r = s.r,
              duty = s.duty, fm = s.fm, fmdepth = s.fmdepth, crush = s.crush, delay = s.delay, reverb = s.reverb })
  else
    seq.note(s, 60, 0.4)
  end
end

local actions = {
  play = app.play,
  new = function()
    app.family = app.family % #gen.family_names + 1
    local fam = gen.family_names[app.family]
    local name, n = fam, 1
    while store()[name .. n] do n = n + 1 end
    store()[name .. n] = app.tab == "sounds" and gen.make(fam, app.rng) or gen.instrument("lead")
    for i, k in ipairs(names()) do if k == name .. n then app.selected = i end end
  end,
  mutate = function()
    local s = current()
    if not s then return end
    for _, p in ipairs(PARAMS[app.tab]) do
      local v = s[p[1]] or 0
      s[p[1]] = math.max(p[2], math.min(p[3], v + (app.rng() - 0.5) * (p[3] - p[2]) * 0.1))
    end
  end,
  wave = function()
    local s = current()
    if not s then return end
    for i, w in ipairs(WAVES) do if w == s.wave then s.wave = WAVES[i % #WAVES + 1]; return end end
    s.wave = WAVES[1]
  end,
  delete = function() local n = names()[app.selected]; if n then store()[n] = nil end; app.selected = 1 end,
  sounds = function() app.tab, app.selected = "sounds", 1 end,
  instruments = function() app.tab, app.selected = "instruments", 1 end,
}

local function buttons()
  local b, labels = {}, { "play", "new", "mutate", "wave", "delete" }
  for i, k in ipairs(labels) do b[#b + 1] = { x = 140 + (i - 1) * 64, y = 230, w = 60, h = 14, label = k } end
  b[#b + 1] = { x = 4, y = 22, w = 56, h = 14, label = "sounds" }
  b[#b + 1] = { x = 62, y = 22, w = 92, h = 14, label = "instruments" }
  return b
end

local KEYS = { "Z", "S", "X", "D", "C", "V", "G", "B", "H", "N", "J", "M" }

function app.update(dt, p)
  if app.tab == "instruments" then
    for i, k in ipairs(KEYS) do if bs.key_pressed(k) then seq.note(current(), 59 + i, 0.3) end end
  end
  local s = current()
  if p.down and s then
    for i, prm in ipairs(PARAMS[app.tab]) do
      local r = { x = 204, y = 40 + (i - 1) * ROW, w = 196, h = 12 }
      if ui.inside(r, p.x, p.y) then s[prm[1]] = ui.slider_value(r, p.x, prm[2], prm[3]) end
    end
  end
  if not p.pressed then return end
  local b = ui.hit(buttons(), p.x, p.y)
  if b then actions[b.label](); app.cart.dirty = true; return end
  if p.x < 130 and p.y >= 40 then
    local i = math.floor((p.y - 40) / 11) + 1
    if names()[i] then app.selected = i; app.play() end
  end
end

function app.draw(cv)
  ui.list(cv, 4, 40, 128, names(), app.selected)
  local s = current()
  if s then
    cv:text("wave: " .. (s.wave or "?"), 170, 24, ui.ACCENT)
    for i, prm in ipairs(PARAMS[app.tab]) do ui.slider(cv, 140, 42 + (i - 1) * ROW, 260, prm[1], s[prm[1]] or 0, prm[2], prm[3]) end
  end
  if app.tab == "instruments" then cv:text("keys Z..M play notes", 140, 214, ui.DIM) end
  for _, b in ipairs(buttons()) do ui.button(cv, b, b.label == app.tab) end
end

return app
