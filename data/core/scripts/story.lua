-- The story: nine days of learning by day and adventures by night (see story/campaign.lua).
-- The KITE reports what the player does as events ("ran", "published", "edited:music"...);
-- events tick off the day's tasks, Mo's challenges and the achievements.
local progress = require("progress")
local campaign = require("story.campaign")

local story = { campaign = campaign, DAYS = #campaign.days }

function story.state()
  local d = progress.get()
  d.story = d.story or {}
  local s = d.story
  s.events = s.events or {}
  s.done = s.done or {}           -- task ids done, per day: done["3:shop"] = true
  s.challenges = s.challenges or {}
  s.achievements = s.achievements or {}
  s.nights = s.nights or {}       -- nights already lived: nights["3"] = true (string keys: saved as JSON)
  return s
end

function story.day() return progress.get().day end

-- Tonight's adventure, or nil when it already happened (or the campaign is over).
function story.tonight()
  local s = story.state()
  local day = story.day()
  local entry = campaign.days[day]
  if not entry or s.nights[tostring(day)] then return nil end
  return entry.night
end

function story.night_done()
  story.state().nights[tostring(story.day())] = true
  progress.save()
end

-- ---- compatibility with the first slice ----
function story.lightning_tonight()
  local t = story.tonight()
  return t ~= nil and t.kind == "lightning" and not story.state().lightning
end

function story.can_enter()
  local s = story.state()
  return s.wand == true or progress.get().teacher == true
end

function story.storm_tonight()
  local t = story.tonight()
  return t ~= nil and t.kind == "storm"
end

function story.storm_district()
  local t = story.tonight()
  return t and t.district or "street"
end

function story.storm_level() return (story.state().storms or 0) + 1 end

function story.after_storm(district)
  local s = story.state()
  s.storms = (s.storms or 0) + 1
  s.storm_done = true
  story.event("storm_won:" .. (district or "street"))
  story.night_done()
end

function story.after_lightning()
  local s = story.state()
  s.lightning, s.wand = true, true
  story.event("night:lightning")
  story.night_done()
end

-- ---- tasks, challenges, achievements ----
local function has_all(events, list)
  for _, e in ipairs(list) do if not events[e] then return false end end
  return true
end

-- Record an event. Returns a list of {kind = "task"|"challenge"|"achievement", id, coins} newly earned.
function story.event(name)
  local s = story.state()
  local new = {}
  local first_time = not s.events[name]
  s.events[name] = true
  local base = name:match("^([^:]+):") -- "ran:fractal_forest" also counts as "ran"
  if base and not s.events[base] then s.events[base] = true end
  local day = story.day()
  local entry = campaign.days[day]
  for _, t in ipairs(entry and entry.tasks or {}) do
    local key = day .. ":" .. t.id
    if not s.done[key] and (t.event == name or t.event == base) then
      s.done[key] = true
      new[#new + 1] = { kind = "task", id = t.id }
    end
  end
  for _, c in ipairs(campaign.challenges) do
    if not s.challenges[c.id] and has_all(s.events, c.events) then
      s.challenges[c.id] = true
      progress.get().coins = progress.get().coins + c.coins
      new[#new + 1] = { kind = "challenge", id = c.id, coins = c.coins }
    end
  end
  for _, a in ipairs(campaign.achievements) do
    if not s.achievements[a.id] and has_all(s.events, a.events) then
      s.achievements[a.id] = true
      new[#new + 1] = { kind = "achievement", id = a.id }
    end
  end
  if first_time or #new > 0 then progress.save() end
  if #new > 0 and story.on_new then story.on_new(new) end
  story.last = new
  return new
end

-- Today's tasks with their done flags.
function story.tasks()
  local s, day = story.state(), story.day()
  local out = {}
  for _, t in ipairs((campaign.days[day] or {}).tasks or {}) do out[#out + 1] = { id = t.id, done = s.done[day .. ":" .. t.id] == true } end
  return out
end

function story.call() return (campaign.days[story.day()] or {}).call end

function story.finished() return story.state().finished == true end

-- After the festival: the sandbox. New Game+ starts the story again but keeps carts, coins and trophies.
function story.finish()
  local s = story.state()
  s.finished = true
  story.event("festival")
  story.night_done()
end

function story.new_game_plus()
  local s = story.state()
  local keep = { achievements = s.achievements, challenges = s.challenges, events = s.events, plus = (s.plus or 0) + 1 }
  progress.get().story = keep
  progress.get().day = 1
  story.event("new_game_plus")
  progress.save()
end

-- Teacher / parent mode: everything open, nights can be chosen, no grinding for coins.
function story.set_teacher(on)
  progress.get().teacher = on and true or nil
  if on then story.state().wand = true end
  progress.save()
end

function story.teacher() return progress.get().teacher == true end

-- Teacher mode: jump to a day (its night will come again).
function story.go_to_day(day)
  progress.get().day = math.max(1, math.min(story.DAYS, day))
  story.state().nights[tostring(progress.get().day)] = nil
  if day > 1 then story.state().wand, story.state().lightning = true, true end
  progress.save()
end

return story
