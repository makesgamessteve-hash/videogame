-- Player settings (comfort, accessibility, quality), kept in the "settings" save, apart from progress.
local json = require("lib.json")

local settings = {}

-- Every option with its choices; the first choice is the default.
settings.OPTIONS = {
  { id = "language", choices = { "auto", "en", "de" } },
  { id = "quality", choices = { "high", "low" } },
  { id = "calm_flashes", choices = { false, true } },     -- softer lightning and damage flashes
  { id = "look", choices = { 1, 1.5, 2, 0.5, 0.75 } },     -- look speed
  { id = "invert", choices = { false, true } },
  { id = "relaxed", choices = { false, true } },
  { id = "gore", choices = { true, false } },              -- blood and gore in the genre games           -- relaxed storms: more hearts, slower glitchlings
  { id = "snap_turn", choices = { true, false } },         -- VR: turn in 30 degree steps
  { id = "vignette", choices = { true, false } },          -- VR: darker edges while moving
}

local BY_ID = {}
for _, o in ipairs(settings.OPTIONS) do BY_ID[o.id] = o end

function settings.load()
  local ok, t = pcall(json.decode, bs.save_read("settings") or "{}")
  settings.values = ok and type(t) == "table" and t or {}
  return settings.values
end

function settings.get(id)
  local v = (settings.values or settings.load())[id]
  local o = BY_ID[id]
  for _, c in ipairs(o.choices) do if c == v then return v end end
  return o.choices[1] -- unknown or broken values fall back to the default
end

function settings.set(id, value)
  settings.get(id)
  settings.values[id] = value
  bs.save_write("settings", json.encode(settings.values))
  settings.apply()
end

-- Step an option to its next choice.
function settings.cycle(id)
  local o, v = BY_ID[id], settings.get(id)
  for i, c in ipairs(o.choices) do
    if c == v then return settings.set(id, o.choices[i % #o.choices + 1]) end
  end
end

-- Push the settings that live in the engine.
function settings.apply()
  bs.render_settings({ tier = settings.get("quality") == "low" and "mobile" or "high" }) -- low: no SSAO, shafts or lamp shadows
end

-- How strong flashes may be (1 = full).
function settings.flash() return settings.get("calm_flashes") and 0.25 or 1 end

return settings
