-- The story so far: the first night's lightning strike (Patch Wand, stepping into games) and the
-- magic storm that reaches the village on the fourth night.
local progress = require("progress")

local story = {}

function story.state()
  local d = progress.get()
  d.story = d.story or {}
  return d.story
end

-- The first night is special: lightning instead of a quiet sleep.
function story.lightning_tonight()
  return progress.get().day == 1 and not story.state().lightning
end

function story.can_enter() return story.state().wand == true end

-- The magic storm arrives on the fourth night (after the lightning) and stays until defeated.
function story.storm_tonight()
  local s = story.state()
  return progress.get().day >= 4 and s.lightning == true and not s.storm_done
end

function story.after_storm()
  story.state().storm_done = true
  progress.save()
end

function story.storm_level() return (story.state().storms or 0) + 1 end

function story.after_lightning()
  local s = story.state()
  s.lightning, s.wand = true, true
  progress.save()
end

return story
