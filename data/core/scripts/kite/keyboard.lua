-- On-screen keyboard for touch screens: letters, digits and the symbols programmers need.
local keyboard = { shift = false, h = 80 }

keyboard.rows = {
  { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "<-" },
  { "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "(", ")" },
  { "a", "s", "d", "f", "g", "h", "j", "k", "l", ":", "=", "\"" },
  { "^", "z", "x", "c", "v", "b", "n", "m", ",", ".", "+", "-", "*" },
  { "tab", "#", "[", "]", "_", "space", "<", ">", "enter" },
}

local WIDE = { space = 3, enter = 2, tab = 1.5 }

-- Layout of all keys inside (x, y, w); returns list of {label, x, y, w, h}.
function keyboard.layout(x, y, w)
  local keys, kh = {}, keyboard.h / #keyboard.rows
  for r, row in ipairs(keyboard.rows) do
    local units = 0
    for _, k in ipairs(row) do units = units + (WIDE[k] or 1) end
    local kx, unit = x, w / units
    for _, k in ipairs(row) do
      local kw = unit * (WIDE[k] or 1)
      keys[#keys + 1] = { label = k, x = kx, y = y + (r - 1) * kh, w = kw, h = kh }
      kx = kx + kw
    end
  end
  return keys
end

-- Turn a tap into an action for the editor: text to insert or a command name.
function keyboard.press(label)
  if label == "^" then keyboard.shift = not keyboard.shift; return nil end
  if label == "<-" then return "backspace" end
  if label == "enter" then return "newline" end
  if label == "space" then return " " end
  if label == "tab" then return "    " end
  if keyboard.shift then
    keyboard.shift = false
    return label:upper()
  end
  return label
end

function keyboard.hit(keys, px, py)
  for _, k in ipairs(keys) do
    if px >= k.x and px < k.x + k.w and py >= k.y and py < k.y + k.h then return k end
  end
end

function keyboard.draw(cv, keys)
  for _, k in ipairs(keys) do
    cv:fill(math.floor(k.x) + 1, math.floor(k.y) + 1, math.floor(k.w) - 2, math.floor(k.h) - 2, 0x2A3550FF)
    local label = keyboard.shift and #k.label == 1 and k.label:upper() or k.label
    cv:text(label, math.floor(k.x + (k.w - #label * 8) / 2), math.floor(k.y + (k.h - 8) / 2), 0xE8E8E8FF)
  end
end

return keyboard
