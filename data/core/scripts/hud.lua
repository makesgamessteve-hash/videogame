-- Heads-up display: crosshair, interaction prompt and short messages.
local util = require("lib.util")

local hud = { message = nil, message_time = 0 }

local WHITE, SHADOW = util.rgba(255, 255, 255), util.rgba(0, 0, 0, 160)

function hud.show(text, seconds)
  hud.message, hud.message_time = text, seconds or 3
end

function hud.update(dt)
  hud.message_time = hud.message_time - dt
  if hud.message_time <= 0 then hud.message = nil end
end

local function centered(text, y)
  local w = bs.screen_size()
  local x = math.floor((w - bs.text_width(text)) / 2)
  bs.rect(x - 3, y - 2, bs.text_width(text) + 6, 12, SHADOW)
  bs.text(text, x, y, WHITE)
end

-- Centered text whose last line sits at y; long text wraps upwards.
function hud.lines(text, y)
  local lines = util.wrap(text, math.floor(bs.screen_size() / 8) - 2)
  for i, line in ipairs(lines) do centered(line, y - (#lines - i) * 13) end
end

function hud.draw(prompt, hint)
  local w, h = bs.screen_size()
  bs.rect(w / 2 - 1, h / 2 - 1, 2, 2, WHITE)
  if prompt then centered(prompt, h / 2 + 16) end
  if hud.message then hud.lines(hud.message, h - 40) end
  if hint then centered(hint, 8) end
end

return hud
