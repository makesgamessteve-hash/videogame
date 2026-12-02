-- Pixel art for Beat Forge (CC BY 4.0).
-- 0-3 notes for the lanes LEFT DOWN UP RIGHT; 4-7 their sockets on the anvil line; 8-11 the sockets lit;
-- 12 a spark; 13 a glowing ingot (the life gauge cap); 16 the anvil (2x2); 18 the hammer (2x2).
local lib = require("tools.art.lib")
local fn = lib.fn

-- An arrow pointing up: a triangle head and a shaft.
local function in_up(x, y)
  if x < 0 or y < 0 or x > 15 or y > 15 then return false end
  local dx = math.abs(x - 7.5)
  if y >= 1 and y <= 8 and dx <= y - 0.5 then return true end
  return y >= 8 and y <= 14 and dx <= 3
end

-- the same arrow turned to face a lane: 0 left, 1 down, 2 up, 3 right
local function inside(dir, x, y)
  if dir == 0 then return in_up(y, x) end
  if dir == 3 then return in_up(y, 15 - x) end
  if dir == 1 then return in_up(x, 15 - y) end
  return in_up(x, y)
end

local function edge(dir, x, y)
  return not (inside(dir, x - 1, y) and inside(dir, x + 1, y) and inside(dir, x, y - 1) and inside(dir, x, y + 1))
end

local LANE = { { 14, 2 }, { 12, 28 }, { 11, 3 }, { 9, 4 } } -- body and shade of each lane's colour

local function note(dir)
  local body, shade = LANE[dir + 1][1], LANE[dir + 1][2]
  return fn(function(x, y)
    if not inside(dir, x, y) then return -1 end
    if edge(dir, x, y) then return 0 end
    if inside(dir, x - 1, y - 1) and not inside(dir, x - 2, y - 2) then return 7 end -- a bright rim on the top left
    return (x + y) % 9 == 0 and shade or body
  end)
end

local function socket(dir, lit)
  local body = LANE[dir + 1][1]
  return fn(function(x, y)
    if not inside(dir, x, y) then return -1 end
    if edge(dir, x, y) then return lit and 7 or 37 end
    if lit then return body end
    return (x + y) % 2 == 0 and 33 or 32
  end)
end

local spark = fn(function(x, y)
  local dx, dy = math.abs(x - 7.5), math.abs(y - 7.5)
  if dx < 1 and dy < 1 then return 7 end
  if (dx < 1 and dy < 4) or (dy < 1 and dx < 4) then return 10 end
  if dx + dy < 3.5 then return 9 end
  return -1
end)

local ingot = fn(function(x, y)
  if y < 5 or y > 11 or x < 1 or x > 14 then return -1 end
  if y == 5 then return (x > 2 and x < 13) and 10 or -1 end
  if y == 11 or x == 1 or x == 14 then return 25 end
  return (x + y) % 5 == 0 and 59 or 9
end)

-- The anvil: a horn on the left, a flat face that glows where the hammer lands, a waist and a foot.
local anvil = fn(function(x, y)
  local face = y >= 6 and y <= 11
  if face then
    local left = y <= 8 and 2 + (8 - y) * 2 or 6 + (y - 9) * 2 -- the horn points left and tapers
    if x >= left and x <= 29 then
      if y == 6 then return (x > 10 and x < 22) and 10 or 39 end
      if y == 7 and x > 11 and x < 21 then return 9 end
      return (x < 6) and 36 or ((x + y) % 7 == 0 and 35 or 37)
    end
    return -1
  end
  if y >= 12 and y <= 19 and x >= 11 and x <= 22 then return (x == 11 or x == 22) and 34 or 36 end
  if y >= 20 and y <= 25 and x >= 7 and x <= 26 then return y == 20 and 37 or ((x + y) % 6 == 0 and 34 or 35) end
  if y >= 26 and y <= 27 and x >= 5 and x <= 28 then return 33 end
  return -1
end, 2)

-- The hammer, tilted: a dark head on a wooden handle.
local hammer = fn(function(x, y)
  local u, v = (x - y) * 0.7071, (x + y) * 0.7071 -- turned 45 degrees
  if u > -6 and u < 6 and v > 6 and v < 15 then
    if v < 7.5 then return 39 end
    return (math.floor(u + v) % 5 == 0) and 34 or 36
  end
  if u > -1.6 and u < 1.6 and v >= 15 and v < 40 then return (math.floor(v) % 6 == 0) and 41 or 42 end
  return -1
end, 2)

-- The title "BEAT FORGE" in a 5x7 letter font, 60x9 pixels over cells 20-23 (the game stretches it).
local FONT = {
  B = { "1111.", "1...1", "1...1", "1111.", "1...1", "1...1", "1111." },
  E = { "11111", "1....", "1....", "1111.", "1....", "1....", "11111" },
  A = { ".111.", "1...1", "1...1", "11111", "1...1", "1...1", "1...1" },
  T = { "11111", "..1..", "..1..", "..1..", "..1..", "..1..", "..1.." },
  F = { "11111", "1....", "1....", "1111.", "1....", "1....", "1...." },
  O = { ".111.", "1...1", "1...1", "1...1", "1...1", "1...1", ".111." },
  R = { "1111.", "1...1", "1...1", "1111.", "1.1..", "1..1.", "1...1" },
  G = { ".1111", "1....", "1....", "1.111", "1...1", "1...1", ".111." },
  [" "] = { ".....", ".....", ".....", ".....", ".....", ".....", "....." },
}
local WORD = "BEAT FORGE"
local function logo_on(x, y) -- is (x, y) of the 60x9 logo inside a letter? (one pixel of margin)
  x, y = x - 1, y - 1
  if x < 0 or y < 0 or y > 6 or x >= #WORD * 6 then return false end
  local ch, col = WORD:sub(x // 6 + 1, x // 6 + 1), x % 6
  return col < 5 and FONT[ch][y + 1]:sub(col + 1, col + 1) == "1"
end
local function logo(part)
  return fn(function(x, y)
    local lx = part * 16 + x
    if logo_on(lx, y) then return y < 3 and 10 or (y < 5 and 9 or 25) end
    for dy = -1, 1 do for dx = -1, 1 do if logo_on(lx + dx, y + dy) then return 0 end end end
    return -1
  end)
end

local sprites = { [20] = logo(0), [21] = logo(1), [22] = logo(2), [23] = logo(3), [12] = spark, [13] = ingot, [16] = anvil, [18] = hammer }
for d = 0, 3 do
  sprites[d] = note(d)
  sprites[4 + d] = socket(d, false)
  sprites[8 + d] = socket(d, true)
end

return { cart = "beat_forge", rows = 4, sprites = sprites }
