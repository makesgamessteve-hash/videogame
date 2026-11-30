-- The story so far. M6: the first night's lightning strike, which gives you the Patch Wand and
-- the power to step into games.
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

function story.after_lightning()
  local s = story.state()
  s.lightning, s.wand = true, true
  progress.save()
end

return story
