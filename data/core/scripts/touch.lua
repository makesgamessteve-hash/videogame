-- On-screen controls for phones and tablets. Active while the last input came from a touch
-- screen. Left half: movement stick. Right half: drag to look. Buttons at the right edge.
local util = require("lib.util")
local i18n = require("i18n")

local touch = { active = false, stick = nil, look = nil, radius = 40 }

touch.buttons = {
  { action = "interact", label = "touch.use",  x = 410, y = 170, w = 60, h = 36 },
  { action = "jump",     label = "touch.jump", x = 410, y = 216, w = 60, h = 36 },
}

local function hit(b, t)
  return t.x >= b.x and t.x <= b.x + b.w and t.y >= b.y and t.y <= b.y + b.h
end

-- Feed one simulation step of touches into input.virtual.
function touch.update(input)
  touch.active = bs.last_device() == "touch"
  if not touch.active then return end
  local v = input.virtual
  v.down = {}
  local sw = bs.screen_size()
  for _, t in ipairs(bs.touches()) do
    local on_button = false
    for _, b in ipairs(touch.buttons) do
      if hit(b, t) then
        on_button = true
        if not t.ended then v.down[b.action] = true end
        if t.began then v.pressed[b.action] = true end
      end
    end
    if not on_button then
      if t.sx < sw / 2 then
        touch.stick = not t.ended and t or nil
        if touch.stick then
          v.move_x = util.clamp((t.x - t.sx) / touch.radius, -1, 1)
          v.move_y = util.clamp((t.sy - t.y) / touch.radius, -1, 1)
        end
      else
        if touch.look and touch.look.id == t.id and not t.began then
          v.look_x = v.look_x + (t.x - touch.look.x)
          v.look_y = v.look_y + (t.y - touch.look.y)
        end
        touch.look = not t.ended and { id = t.id, x = t.x, y = t.y } or nil
      end
    end
  end
end

-- use_label: what the "interact" button does in this mode (a string key), defaults to "Use".
function touch.draw(use_label)
  if not touch.active then return end
  local light, dark = util.rgba(255, 255, 255, 90), util.rgba(20, 24, 40, 120)
  if touch.stick then
    local s = touch.stick
    bs.rect(s.sx - touch.radius, s.sy - touch.radius, touch.radius * 2, touch.radius * 2, dark)
    bs.rect(s.x - 8, s.y - 8, 16, 16, light)
  end
  for _, b in ipairs(touch.buttons) do
    bs.rect(b.x, b.y, b.w, b.h, dark)
    local label = i18n.t(b.action == "interact" and use_label or b.label)
    bs.text(label, b.x + (b.w - bs.text_width(label)) / 2, b.y + b.h / 2 - 4, light)
  end
end

return touch
