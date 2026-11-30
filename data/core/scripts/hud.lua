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

function hud.draw(prompt, hint)
  local w, h = bs.screen_size()
  bs.rect(w / 2 - 1, h / 2 - 1, 2, 2, WHITE)
  if prompt then centered(prompt, h / 2 + 16) end
  if hud.message then centered(hud.message, h - 40) end
  if hint then centered(hint, 8) end
end

return hud
