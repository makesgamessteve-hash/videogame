-- Small widgets shared by the KITE creative apps. Everything draws into a canvas texture.
local ui = { TEXT = 0xE8E8E8FF, DIM = 0x7E8C99FF, PANEL = 0x2A3550FF, ACCENT = 0xFFA300FF, SEL = 0x29ADFFFF }

ui.palette = {
  0x000000, 0x1D2B53, 0x7E2553, 0x008751, 0xAB5236, 0x5F574F, 0xC2C3C7, 0xFFF1E8,
  0xFF004D, 0xFFA300, 0xFFEC27, 0x00E436, 0x29ADFF, 0x83769C, 0xFF77A8, 0xFFCCAA,
  0x291814, 0x111D35, 0x422136, 0x125359, 0x742F29, 0x49333B, 0xA28879, 0xF3EF7D,
  0xBE1250, 0xFF6C24, 0xA8E72E, 0x00B543, 0x065AB5, 0x754665, 0xFF6E59, 0xFF9D81 }
function ui.color(i) return ui.palette[i + 1] << 8 | 0xFF end

function ui.inside(r, x, y) return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

function ui.hit(list, x, y)
  for _, r in ipairs(list) do if ui.inside(r, x, y) then return r end end
end

function ui.button(cv, b, active)
  cv:fill(b.x, b.y, b.w, b.h, active and ui.SEL or ui.PANEL)
  cv:rect(b.x, b.y, b.w, b.h, ui.ACCENT)
  cv:text(b.label, b.x + (b.w - #b.label * 8) // 2, b.y + (b.h - 8) // 2, ui.TEXT)
end

-- Horizontal slider for value in [lo, hi]; returns its rectangle.
function ui.slider(cv, x, y, w, label, value, lo, hi)
  cv:text(label, x, y, ui.DIM)
  local bx = x + 64
  cv:fill(bx, y + 3, w - 64, 2, ui.PANEL)
  local t = (value - lo) / (hi - lo)
  cv:fill(bx + math.floor(t * (w - 68)), y, 4, 8, ui.ACCENT)
  cv:text(string.format("%.3g", value), x + w + 4, y, ui.TEXT)
  return { x = bx, y = y - 2, w = w - 64, h = 12 }
end

function ui.slider_value(r, px, lo, hi)
  local t = math.max(0, math.min(1, (px - r.x) / r.w))
  return lo + (hi - lo) * t
end

-- A vertical list of names; returns rectangles with .index.
function ui.list(cv, x, y, w, names, selected)
  local rows = {}
  for i, n in ipairs(names) do
    local r = { x = x, y = y + (i - 1) * 11, w = w, h = 11, index = i }
    if i == selected then cv:fill(r.x, r.y, r.w, r.h, ui.PANEL) end
    cv:text(n:sub(1, w // 8), x + 2, r.y + 2, i == selected and ui.ACCENT or ui.TEXT)
    rows[#rows + 1] = r
  end
  return rows
end

function ui.sorted_keys(t)
  local k = {}
  for name in pairs(t or {}) do k[#k + 1] = name end
  table.sort(k)
  return k
end

return ui
