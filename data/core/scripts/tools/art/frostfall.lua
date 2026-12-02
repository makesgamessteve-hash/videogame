-- Pixel art for Frostfall (CC BY 4.0).
-- 0-31 the land and what you build; 32-47 people, animals and night shades; 48-65 items;
-- 66-67 small HUD icons (four 8x8 icons each); 68 the rescue helicopter (32x32).
local lib = require("tools.art.lib")
local fn, hash, text = lib.fn, lib.hash, lib.text

-- a 16x16 canvas to paint shapes on; -1 is see-through
local function canvas(base)
  local g = {}
  for y = 0, 15 do
    g[y] = {}
    for x = 0, 15 do g[y][x] = type(base) == "function" and base(x, y) or (base or -1) end
  end
  local c = {}
  function c.box(x0, y0, x1, y1, col)
    for y = y0, y1 do for x = x0, x1 do g[y][x] = col end end
    return c
  end
  function c.dot(x, y, col) g[y][x] = col; return c end
  function c.disc(cx, cy, r, col)
    for y = 0, 15 do
      for x = 0, 15 do if (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r then g[y][x] = col end end
    end
    return c
  end
  function c.line(x0, y0, x1, y1, col)
    local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0))
    for i = 0, n do
      local x, y = math.floor(x0 + (x1 - x0) * i / n + 0.5), math.floor(y0 + (y1 - y0) * i / n + 0.5)
      g[y][x] = col
    end
    return c
  end
  function c.sprite() return fn(function(x, y) return g[y][x] end) end
  return c
end

local function snow_at(x, y, seed)
  local h = hash(x, y, seed)
  if h < 0.06 then return 7 end
  if h < 0.11 then return 6 end
  if h < 0.13 then return 51 end
  return 39
end
local snow = fn(function(x, y) return snow_at(x, y, 11) end)
local snow2 = fn(function(x, y)
  if (x - 7) ^ 2 / 30 + (y - 11) ^ 2 / 6 < 1 and y > 10 then return y > 12 and 6 or 7 end -- a drift
  return snow_at(x, y, 12)
end)

local function pine(seed, snowy)
  return fn(function(x, y)
    if y >= 13 and x >= 7 and x <= 8 then return 41 end
    for _, t in ipairs({ { 2, 5 }, { 6, 7 }, { 10, 8 } }) do -- three tiers: top row, height
      local top, h = t[1], t[2]
      local dy = y - top
      if dy >= 0 and dy < h - 2 + top // 3 and math.abs(x - 7.5) <= 1 + dy * 0.9 then
        if dy <= 1 or (snowy and dy == 2 and hash(x, y, seed) < 0.6) then return 7 end
        if x < 7.5 then return hash(x, y, seed) < 0.3 and 46 or 45 end
        return hash(x, y, seed) < 0.3 and 45 or 44
      end
    end
    if y == 0 and x >= 7 and x <= 8 then return 7 end
    if y == 1 and x >= 7 and x <= 8 then return 7 end
    return -1
  end)
end

local stump = canvas(function(x, y) return snow_at(x, y, 13) end)
  .box(5, 8, 10, 12, 41).box(5, 7, 10, 8, 43).dot(7, 7, 42).dot(8, 8, 42).box(4, 12, 11, 12, 40).sprite()

local function rock(seed)
  return fn(function(x, y)
    local d = ((x - 7.5) / 7) ^ 2 + ((y - 9) / 6.5) ^ 2
    if d > 1 then return -1 end
    if y < 6 + hash(x, 0, seed) * 2 then return 7 end -- snow cap
    if d > 0.75 then return 34 end
    local h = hash(x, y, seed)
    if x - y > 2 then return h < 0.3 and 36 or 35 end
    return h < 0.25 and 38 or 37
  end)
end

local ice = fn(function(x, y)
  if (x + y * 2) % 13 == 0 and hash(x, y, 21) < 0.7 then return 7 end
  if (x * 3 - y) % 17 == 0 then return 50 end
  return hash(x, y, 22) < 0.12 and 39 or 51
end)
local hole = fn(function(x, y)
  local d = ((x - 7.5) / 6) ^ 2 + ((y - 8) / 4.5) ^ 2
  if d <= 0.6 then return hash(x, y, 23) < 0.15 and 50 or 49 end
  if d <= 1 then return 7 end
  return hash(x, y, 22) < 0.12 and 39 or 51
end)

local function bush(berries)
  return fn(function(x, y)
    local d = ((x - 7.5) / 7) ^ 2 + ((y - 9) / 6) ^ 2
    if d > 1 then return -1 end
    if berries and hash(x, y, 31) < 0.16 and d < 0.8 then return 24 end
    if y < 6 then return 7 end
    return hash(x, y, 32) < 0.4 and 46 or (berries and 45 or 55)
  end)
end

local cliff = fn(function(x, y)
  local h = hash(x, y, 41)
  if y < 3 + math.floor(hash(x, 1, 42) * 3) then return 7 end
  if (x + y) % 7 == 0 then return 33 end
  return h < 0.3 and 35 or 34
end)
local ridge = fn(function(x, y)
  local h = hash(x, y, 43)
  if h < 0.08 then return 37 end
  if h < 0.14 then return 51 end
  return h < 0.4 and 6 or 39
end)
local cave_floor = fn(function(x, y)
  local h = hash(x, y, 44)
  if h < 0.1 then return 35 end
  return h < 0.5 and 33 or 34
end)
local cave_wall = fn(function(x, y)
  local h = hash(x, y, 45)
  if y % 5 == 0 or (x + (y // 5) * 4) % 8 == 0 then return 32 end
  return h < 0.3 and 35 or 34
end)
local mushroom = canvas(function(x, y) return hash(x, y, 44) < 0.5 and 33 or 34 end)
  .box(4, 9, 5, 12, 43).disc(4.5, 8, 2.5, 54).dot(4, 7, 7)
  .box(10, 7, 11, 12, 43).disc(10.5, 6, 3, 54).dot(9, 5, 7).dot(11, 6, 7).sprite()

local function crate(open)
  local c = canvas(-1).box(1, 4, 14, 14, 41).box(2, 5, 13, 13, 42)
  c.line(2, 5, 13, 13, 41).line(13, 5, 2, 13, 41).box(1, 4, 14, 4, 40).box(1, 14, 14, 14, 40)
  if open then
    c.box(2, 5, 13, 9, 40).box(0, 1, 15, 3, 42).box(0, 3, 15, 3, 41)
  else
    c.box(1, 2, 14, 3, 7)
  end
  return c.sprite()
end

-- the crashed plane: body, nose, tail and a broken wing (all on snow)
local function plane(part)
  return fn(function(x, y)
    local base = snow_at(x, y, 50 + part)
    if part == 3 then -- wing
      if y >= 6 and y <= 10 and x + y > 6 then return (x % 4 == 0) and 37 or (y == 6 and 7 or 38) end
      return base
    end
    if y < 3 or y > 13 then return base end
    if part == 1 and x < 2 + math.abs(y - 8) // 2 then return base end -- nose tip
    if part == 2 and x > 12 - (y - 3) and y < 8 then -- tail fin
      return base
    end
    if y == 3 then return 7 end
    if y >= 6 and y <= 7 and (x % 4 == 1 or x % 4 == 2) and part ~= 2 then return part == 1 and 49 or 51 end
    if y == 10 then return 8 end
    if part == 0 and x >= 6 and x <= 9 and y >= 5 and y <= 12 then return 33 end -- the torn door
    if y > 11 then return 37 end
    return 38
  end)
end

local function flame(f)
  return fn(function(x, y)
    if y >= 12 and y <= 14 and (math.abs(x - 7.5) < 6) then return (x + y) % 3 == 0 and 40 or 41 end
    if y >= 13 and (x < 2 or x > 13) then return -1 end
    local w = (15 - y) * 0.45 + (f == 1 and 0 or 0.6) * math.sin(y + x)
    local dx = math.abs(x - 7.5 - (f == 1 and 0.5 or -0.5) * math.sin(y * 0.8))
    if y < 2 or y > 12 then return (y > 12 and math.abs(x - 7.5) < 3) and 34 or -1 end
    if dx < w * 0.35 then return 10 end
    if dx < w * 0.7 then return 9 end
    if dx < w then return 25 end
    return -1
  end)
end
local fire_out = canvas(-1).box(2, 12, 13, 14, 41).line(2, 11, 13, 14, 40).line(2, 14, 13, 11, 40)
  .box(5, 12, 10, 13, 35).dot(7, 12, 8).dot(9, 13, 25).sprite()

local shelter = fn(function(x, y)
  -- a lean-to of branches with snow on top
  local base = -1
  local top = 15 - y
  if y >= 3 and x >= 1 and x <= 14 and x >= 15 - (y + 2) * 1.0 - 2 then
    if y <= 4 then return 7 end
    if x > 11 then return (y % 2 == 0) and 41 or 40 end
    if x + y > 22 then return 21 end
    return (x + y) % 3 == 0 and 40 or ((y % 3 == 0) and 46 or 41)
  end
  return base
end)
local cabin = canvas(-1)
  .box(1, 6, 14, 14, 41).box(0, 3, 15, 5, 7).box(2, 2, 13, 2, 7).box(4, 1, 11, 1, 6)
cabin.box(6, 9, 9, 14, 40).box(2, 8, 4, 10, 58).box(11, 8, 13, 10, 58)
for y = 7, 14, 2 do cabin.box(1, y, 5, y, 40).box(10, y, 14, y, 40) end
cabin = cabin.sprite()
local chest = canvas(-1).box(1, 5, 14, 14, 42).box(1, 5, 14, 8, 41).box(1, 8, 14, 8, 40)
  .box(1, 14, 14, 14, 40).box(7, 7, 8, 10, 58).box(1, 3, 14, 4, 7).sprite()
local function signal(f)
  return fn(function(x, y)
    -- a tall pile of logs; lit, it burns high
    if y >= 8 and math.abs(x - 7.5) < (y - 4) * 0.8 then return (x * 2 + y) % 5 == 0 and 40 or ((x + y) % 2 == 0 and 41 or 42) end
    if f > 0 then
      local w = (y + 1) * 0.3 + math.sin(y * 0.9 + f * 2)
      local dx = math.abs(x - 7.5)
      if dx < w * 0.4 then return 10 end
      if dx < w * 0.8 then return 9 end
      if dx < w * 1.1 then return 25 end
    elseif y >= 5 and y < 8 and math.abs(x - 7.5) < 2 then return 41 end
    return -1
  end)
end
local blood = fn(function(x, y)
  local d = ((x - 7.5) / 5) ^ 2 + ((y - 9) / 3) ^ 2
  if d < 1 and hash(x, y, 70) < 0.8 then return hash(x, y, 71) < 0.3 and 53 or 54 end
  if hash(x, y, 72) < 0.04 then return 54 end
  return -1
end)
local rock2 = rock(46)

-- people and animals
local P = { ["."] = -1, k = 32, h = 43, H = 22, f = 15, e = 0, o = 9, O = 25, w = 7, b = 49, d = 40 }
local body_front = { "...kooooooook...", "..koOoowwooOok..", "..kfkoowwookfk..", "...kOooooooOk...",
  "...kkbbbbbbkk...", "....kbbkkbbk...." }
local function rows(...)
  local out = {}
  for _, part in ipairs({ ... }) do for _, r in ipairs(part) do out[#out + 1] = r end end
  return out
end
local head_front = { "................", ".....kkkkkk.....", "....khhhhhhk....", "...khhkkkkhhk...",
  "...khkffffkhk...", "...khfeffefhk...", "...khffffffhk...", "....kkhhhhkk...." }
local head_back = { "................", ".....kkkkkk.....", "....khhhhhhk....", "...khhHHHHhhk...",
  "...khHHHHHHhk...", "...khHHHHHHhk...", "...khhHHHHhhk...", "....kkhhhhkk...." }
local body_back = { "...kooooooook...", "..koOooooooOok..", "..kfkookfk......", "...kOooooooOk...",
  "...kkbbbbbbkk...", "....kbbkkbbk...." }
body_back[3] = "..kfkoooooookfk."
body_back[3] = "..kfk" .. "oooooo" .. "kfk.."
local feet1 = { "....kddk.kddk...", "....kkkk.kkkk..." }
local feet2 = { "....kddk.kbbk...", "....kkkk.kddk..." }
local side = { "................", "......kkkkk.....", ".....khhhhhk....", "....khhhkffk....",
  "....khhkfffek...", "....khhkffffk...", "....khhhkfffk...", ".....kkhhhkk....",
  "....kooooook....", "....kOoooowok...", "....kOookfffk...", "....kOooooook...",
  "....kkbbbbbk....", ".....kbbkbbk....", ".....kddkddk....", ".....kkkkkkk...." }
local side2 = {}
for i = 1, 13 do side2[i] = side[i] end
side2[14], side2[15], side2[16] = "....kbbk.kbbk...", "...kddk...kddk..", "...kkkk...kkkk.."

local R = { ["."] = -1, k = 33, w = 7, g = 38, e = 0, p = 14 }
local rabbit = { "................", "................", "................", "..........kk....",
  ".........kgk....", ".........kwkkk..", "........kwwkgk..", "...kkkkkwwwwk...",
  "..kwwwwwwwwewk..", ".kgwwwwwwwwwwpk.", ".kgwwwwwwwwwkk..", "..kgwwwwwwwk....",
  "..kggwwkkgwk....", "...kkkk..kkkk...", "................", "................" }
local rabbit2 = {}
for i = 1, 16 do rabbit2[i] = rabbit[i] end
rabbit2[13], rabbit2[14] = "..kggwk..kgwwk..", ".kkkk....kkkkk.."

local D = { ["."] = -1, k = 16, b = 42, B = 41, l = 43, a = 22, e = 0 }
local deer = { "..........a.a...", "..........aaa.a.", "...........aaa..", "...........kbk..",
  "..........kbbek.", "..........kbbbbk", "..........kbbkk.", "..kkkkkkkkkbbk..",
  ".kbbbbbbbbbbbk..", "kBbbbbbbbbbbbk..", ".kbllllllllbbk..", "..kbk.....kbk...",
  "..kbk.....kbk...", "..kbk.....kbk...", "..kkk.....kkk...", "................" }
local deer2 = {}
for i = 1, 16 do deer2[i] = deer[i] end
deer2[13], deer2[14], deer2[15] = ".kbk.......kbk..", ".kbk.......kbk..", ".kkk.......kkk.."

local Wk = { ["."] = -1, k = 32, g = 36, G = 35, l = 38, e = 10 }
local wolf = { "................", "................", "................", "................",
  "............k...", "...........kgk..", "..........kgggk.", "k.........kgegkk",
  "kgk......kggggGk", ".kgkkkkkkggggkk.", "..kgggggggggk...", "..kgllllllgGk...",
  "..kgk.....kgk...", "..kgk.....kgk...", "..kk.......kk...", "................" }
local wolf2 = {}
for i = 1, 16 do wolf2[i] = wolf[i] end
wolf2[13], wolf2[14], wolf2[15] = ".kgk.......kgk..", "kgk.........kgk.", "kk...........kk."

local function shade(test) return fn(function(x, y) return test(x, y) and 48 or -1 end) end
local slash = fn(function(x, y)
  local d = math.sqrt((x - 2) ^ 2 + (y - 14) ^ 2)
  if d > 11 and d < 13.5 and x > 1 and y < 13 then return d < 12.3 and 7 or 6 end
  return -1
end)

-- items
local wood = canvas(-1).box(2, 9, 13, 12, 41).box(2, 9, 13, 9, 42).disc(13, 10.5, 1.8, 43).dot(13, 10, 41)
  .box(4, 5, 13, 8, 40).box(4, 5, 13, 5, 41).disc(13, 6.5, 1.8, 43).sprite()
local stone = canvas(-1).disc(6, 9, 4, 36).disc(10, 10, 3.5, 37).disc(9, 8, 2, 38).dot(5, 7, 38).sprite()
local berry = canvas(-1).disc(5, 9, 2.6, 54).disc(10, 10, 2.6, 24).disc(8, 6, 2.6, 54).dot(4, 8, 14)
  .dot(9, 9, 14).dot(7, 5, 14).line(8, 3, 10, 1, 46).sprite()
local function meat(cooked)
  return canvas(-1).disc(6, 8, 4.5, cooked and 41 or 54).disc(5, 7, 2, cooked and 42 or 14)
    .line(9, 10, 13, 14, 7).dot(13, 13, 7).dot(14, 14, 7).dot(12, 14, 7).sprite()
end
local function fishy(cooked)
  local body, belly = cooked and 57 or 37, cooked and 58 or 38
  return fn(function(x, y)
    local d = ((x - 7) / 5.5) ^ 2 + ((y - 8) / 3) ^ 2
    if d < 1 then
      if x == 10 and y == 7 then return 0 end
      return y > 8 and belly or body
    end
    if x >= 12 and x <= 15 and math.abs(y - 8) <= (x - 12) then return body end
    return -1
  end)
end
local fur = canvas(-1).box(2, 4, 13, 12, 42).box(1, 5, 14, 11, 42).box(3, 5, 12, 11, 43)
  .dot(1, 4, 42).dot(14, 4, 42).dot(1, 12, 42).dot(14, 12, 42).box(6, 7, 9, 9, 22).sprite()
local water = canvas(-1).box(5, 3, 10, 4, 36).box(4, 5, 11, 13, 50).box(4, 5, 11, 6, 51).box(6, 8, 7, 11, 51).sprite()
local scrap = canvas(-1).box(2, 6, 12, 10, 37).line(2, 6, 12, 10, 38).box(4, 3, 7, 13, 36).dot(5, 5, 38).dot(10, 8, 35).sprite()
local cloth = canvas(-1).box(2, 4, 13, 12, 8).box(2, 4, 13, 5, 30).line(2, 8, 13, 8, 24).line(2, 12, 13, 12, 24).sprite()
local tin = canvas(-1).box(4, 4, 11, 13, 37).box(4, 6, 11, 11, 8).box(5, 7, 10, 10, 9).box(4, 4, 11, 4, 38).sprite()
local mush_item = canvas(-1).box(7, 8, 8, 13, 43).disc(7.5, 7, 4, 54).dot(6, 5, 7).dot(9, 6, 7).sprite()
local axe = canvas(-1).line(4, 14, 11, 3, 41).line(5, 14, 12, 3, 42).box(9, 2, 13, 6, 37).box(12, 1, 14, 7, 38).sprite()
local pick = canvas(-1).line(4, 14, 10, 4, 41).line(5, 14, 11, 4, 42).line(3, 4, 13, 3, 37).line(3, 5, 13, 4, 38)
  .dot(2, 6, 37).dot(14, 6, 37).sprite()
local spear = canvas(-1).line(2, 14, 11, 5, 41).line(3, 14, 12, 5, 42).line(11, 4, 14, 1, 37).line(12, 4, 14, 2, 38)
  .box(10, 4, 12, 6, 6).sprite()
local torch = canvas(-1).line(6, 14, 8, 7, 41).line(7, 14, 9, 7, 40).box(7, 5, 10, 7, 8).disc(9, 3, 2, 9).dot(9, 3, 10).sprite()
local coat = canvas(-1).box(4, 3, 11, 14, 42).box(2, 4, 4, 11, 42).box(11, 4, 13, 11, 42).box(5, 2, 10, 3, 43)
  .line(7, 4, 7, 14, 41).box(2, 11, 4, 12, 43).box(11, 11, 13, 12, 43).sprite()

-- four 8x8 HUD icons per cell: health, warmth, hunger, thirst | stamina, sun, moon, snowflake
local icons1 = canvas(-1)
icons1.box(1, 2, 2, 4, 8).box(4, 2, 5, 4, 8).box(1, 3, 6, 4, 8).box(2, 5, 5, 5, 8).box(3, 6, 4, 6, 8).dot(1, 2, 14)
icons1.box(11, 4, 12, 6, 9).box(10, 5, 13, 6, 9).dot(11, 2, 25).box(11, 3, 12, 3, 25).box(11, 5, 12, 6, 10).box(9, 7, 14, 7, 41)
icons1.disc(3, 11.5, 2.5, 42).line(5, 13, 6, 14, 7).dot(2, 10, 43)
icons1.box(11, 9, 12, 10, 51).box(10, 11, 13, 13, 50).box(11, 14, 12, 14, 50).dot(11, 12, 51)
icons1 = icons1.sprite()
local icons2 = canvas(-1)
icons2.line(4, 1, 2, 4, 10).line(2, 4, 5, 4, 10).line(5, 4, 3, 7, 10)
icons2.disc(11.5, 3.5, 2.5, 10).dot(11, 0, 58).dot(11, 7, 58).dot(8, 3, 58).dot(15, 3, 58)
icons2.disc(3.5, 11.5, 3, 58).disc(5, 10.5, 2.5, -1)
icons2.line(11, 8, 11, 15, 7).line(8, 11, 15, 11, 7).line(9, 9, 13, 13, 51).line(13, 9, 9, 13, 51)
icons2 = icons2.sprite()

local heli = fn(function(x, y)
  -- the rescue helicopter, from the side: rotor, body, tail and skids
  if y == 4 and x >= 1 and x <= 30 then return 33 end
  if y >= 5 and y <= 6 and x >= 13 and x <= 15 then return 35 end
  local d = ((x - 12) / 9) ^ 2 + ((y - 13) / 6) ^ 2
  if d < 1 then
    if x >= 13 and y >= 9 and y <= 12 and ((x - 13) / 7) ^ 2 + ((y - 12) / 4) ^ 2 < 1 then return 51 end
    if y == 15 or y == 16 then return 7 end
    return y > 14 and 54 or 8
  end
  if x >= 20 and x <= 29 and y >= 11 and y <= 13 then return y == 12 and 7 or 8 end
  if x >= 27 and x <= 29 and y >= 7 and y <= 13 then return 8 end
  if y == 21 and x >= 5 and x <= 20 then return 33 end
  if y == 20 and (x == 8 or x == 17) then return 33 end
  return -1
end, 2)

return {
  cart = "frostfall",
  rows = 10,
  sprites = {
    [0] = snow, [1] = snow2, [2] = pine(1, false), [3] = pine(2, true),
    [4] = stump, [5] = rock(5), [6] = ice, [7] = hole,
    [8] = bush(true), [9] = bush(false), [10] = cliff, [11] = ridge,
    [12] = cave_floor, [13] = cave_wall, [14] = mushroom, [15] = crate(false),
    [16] = crate(true), [17] = plane(0), [18] = plane(1), [19] = plane(2),
    [20] = plane(3), [21] = flame(1), [22] = flame(2), [23] = fire_out,
    [24] = shelter, [25] = cabin, [26] = chest, [27] = signal(0),
    [28] = signal(1), [29] = signal(2), [30] = blood, [31] = rock2,
    [32] = text(rows(head_front, body_front, feet1), P), [33] = text(rows(head_front, body_front, feet2), P),
    [34] = text(rows(head_back, body_back, feet1), P), [35] = text(rows(head_back, body_back, feet2), P),
    [36] = text(side, P), [37] = text(side2, P), [38] = text(rabbit, R), [39] = text(rabbit2, R),
    [40] = text(deer, D), [41] = text(deer2, D), [42] = text(wolf, Wk), [43] = text(wolf2, Wk),
    [44] = shade(function(x, y) return x % 2 == 0 and y % 2 == 0 end),
    [45] = shade(function(x, y) return (x + y) % 2 == 0 end),
    [46] = shade(function(x, y) return not (x % 2 == 1 and y % 2 == 1) end),
    [47] = slash,
    [48] = wood, [49] = stone, [50] = berry, [51] = meat(false), [52] = meat(true), [53] = fishy(false),
    [54] = fishy(true), [55] = fur, [56] = water, [57] = scrap, [58] = cloth, [59] = tin, [60] = mush_item,
    [61] = axe, [62] = pick, [63] = spear, [64] = torch, [65] = coat, [66] = icons1, [67] = icons2,
    [68] = heli,
  },
}
