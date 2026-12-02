-- Pixel art for Brightmoor (CC BY 4.0).
-- 0-7 land and roads; 8-19 the three zones (empty lot and three sizes each); 20-28 buildings;
-- 29-30 fire; 31 the bulldozer; 32 the fire truck; 34 the "no power" sign.
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- a 16x16 canvas to paint boxes on; -1 is see-through
local function canvas()
  local g = {}
  for y = 0, 15 do
    g[y] = {}
    for x = 0, 15 do g[y][x] = -1 end
  end
  local c = { g = g }
  function c.box(x0, y0, x1, y1, col)
    for y = y0, y1 do for x = x0, x1 do g[y][x] = col end end
    return c
  end
  function c.dot(x, y, col) g[y][x] = col; return c end
  function c.windows(x0, y0, x1, y1, dx, dy, lit, dark, seed)
    for y = y0, y1, dy do
      for x = x0, x1, dx do g[y][x] = hash(x, y, seed) < 0.6 and lit or dark end
    end
    return c
  end
  function c.sprite() return fn(function(x, y) return g[y][x] end) end
  return c
end

local grass = fn(function(x, y)
  local h = hash(x, y, 81)
  if h < 0.07 then return 47 end
  if h < 0.14 then return 45 end
  return 46
end)
local water = fn(function(x, y)
  local h = hash(x, y, 82)
  if (x + y * 3) % 11 == 0 then return 51 end
  return h < 0.2 and 49 or 50
end)
local water2 = fn(function(x, y)
  if (x + 5 + y * 3) % 11 == 0 then return 51 end
  return hash(x, y, 83) < 0.2 and 49 or 50
end)
local trees = fn(function(x, y)
  for _, t in ipairs({ { 4, 5, 4 }, { 11, 4, 3.5 }, { 8, 10, 4.5 } }) do
    local d = math.sqrt((x - t[1]) ^ 2 + (y - t[2]) ^ 2)
    if d < t[3] then
      if x - t[1] + y - t[2] < -2 then return 47 end
      return hash(x, y, 84) < 0.25 and 44 or 45
    end
  end
  if (x == 8 and y >= 14) then return 41 end
  return -1
end)

local function road(h, v)
  return fn(function(x, y)
    local onh = h and y >= 3 and y <= 12
    local onv = v and x >= 3 and x <= 12
    if not onh and not onv then return -1 end
    if onh and not onv and (y == 3 or y == 12) then return 37 end
    if onv and not onh and (x == 3 or x == 12) then return 37 end
    if onh and not v and y == 7 and x % 6 < 3 then return 10 end
    if onv and not h and x == 7 and y % 6 < 3 then return 10 end
    return hash(x, y, 85) < 0.1 and 33 or 34
  end)
end
local rubble = fn(function(x, y)
  local h = hash(x, y, 86)
  if (x - 8) ^ 2 + (y - 10) ^ 2 > 40 then return -1 end
  if h < 0.3 then return 35 end
  if h < 0.5 then return 33 end
  if h < 0.6 then return 41 end
  return 36
end)

-- an empty lot: a fence in the zone's colour
local function lot(col)
  return fn(function(x, y)
    if (x == 1 or x == 14 or y == 1 or y == 14) and x >= 1 and x <= 14 and y >= 1 and y <= 14 then
      return (x + y) % 3 == 0 and -1 or col
    end
    return -1
  end)
end

local function house()
  local c = canvas()
  c.box(3, 8, 12, 14, 43).box(2, 5, 13, 7, 54).box(4, 3, 11, 4, 54).box(4, 10, 5, 11, 51).box(10, 10, 11, 11, 51)
  c.box(7, 11, 8, 14, 41).box(10, 2, 11, 4, 36)
  return c.sprite()
end
local function houses()
  local c = canvas()
  c.box(1, 7, 7, 14, 15).box(0, 4, 8, 6, 54).box(2, 9, 3, 10, 51).box(5, 11, 6, 14, 41)
  c.box(8, 5, 15, 14, 43).box(8, 2, 15, 4, 24).box(9, 7, 10, 8, 51).box(13, 7, 14, 8, 51).box(9, 10, 10, 11, 51)
  c.box(12, 11, 13, 14, 41)
  return c.sprite()
end
local function flats()
  local c = canvas()
  c.box(2, 1, 13, 15, 42).box(2, 0, 13, 0, 54).box(1, 15, 14, 15, 35)
  c.windows(3, 2, 12, 12, 3, 3, 23, 49, 87).box(7, 13, 8, 15, 41)
  return c.sprite()
end
local function shop()
  local c = canvas()
  c.box(2, 6, 13, 14, 39).box(1, 4, 14, 6, 12).box(3, 4, 4, 6, 7).box(7, 4, 8, 6, 7).box(11, 4, 12, 6, 7)
  c.box(3, 9, 7, 13, 51).box(9, 9, 11, 14, 28)
  return c.sprite()
end
local function shops()
  local c = canvas()
  c.box(1, 3, 14, 14, 38).box(1, 2, 14, 3, 49).windows(2, 5, 13, 7, 2, 2, 51, 50, 88)
  c.box(2, 10, 6, 13, 51).box(9, 10, 13, 13, 51).box(7, 10, 8, 14, 28).box(1, 8, 14, 8, 14)
  return c.sprite()
end
local function tower()
  local c = canvas()
  c.box(3, 0, 12, 15, 50).box(4, 0, 11, 0, 51).windows(4, 1, 11, 13, 2, 2, 51, 23, 89)
  c.box(7, 1, 8, 15, 49).box(2, 15, 13, 15, 35)
  return c.sprite()
end
local function workshop()
  local c = canvas()
  c.box(1, 7, 14, 14, 55).box(1, 5, 14, 6, 41).box(3, 10, 6, 14, 36).box(9, 9, 12, 11, 23)
  return c.sprite()
end
local function factory()
  local c = canvas()
  c.box(0, 7, 15, 14, 36).box(0, 6, 3, 7, 35).box(4, 5, 7, 7, 35).box(8, 4, 11, 7, 35)
  c.box(12, 1, 13, 7, 54).box(12, 1, 13, 1, 7).box(2, 10, 4, 12, 9).box(7, 10, 9, 12, 9).box(11, 10, 14, 14, 33)
  return c.sprite()
end
local function plant_big()
  local c = canvas()
  c.box(0, 6, 15, 14, 37).box(1, 9, 3, 11, 9).box(6, 9, 8, 11, 9).box(11, 10, 14, 14, 33)
  c.box(2, 0, 4, 5, 39).box(9, 2, 11, 5, 39).box(2, 0, 4, 0, 6).box(0, 15, 15, 15, 35)
  return c.sprite()
end

local power_plant = (function()
  local c = canvas()
  c.box(0, 8, 15, 15, 36).box(1, 2, 5, 8, 38).box(0, 1, 6, 2, 39).box(9, 4, 13, 8, 38).box(8, 3, 14, 4, 39)
  c.box(2, 10, 6, 12, 10).box(9, 10, 13, 12, 10).box(7, 13, 8, 15, 33)
  c.dot(3, 0, 7).dot(11, 2, 7)
  return c.sprite()
end)()
local power_line = fn(function(x, y)
  if x == 7 or x == 8 then return y >= 2 and 41 or -1 end
  if y == 3 and x >= 2 and x <= 13 then return 40 end
  if (y == 4 and (x == 2 or x == 13)) then return 10 end
  if y == 5 and x % 4 == 2 then return 0 end
  return -1
end)
local water_tower = (function()
  local c = canvas()
  c.box(3, 1, 12, 7, 50).box(4, 0, 11, 0, 51).box(3, 4, 12, 4, 51).box(4, 8, 5, 15, 37).box(10, 8, 11, 15, 37)
  c.box(5, 11, 10, 11, 37).box(7, 8, 8, 15, 36)
  return c.sprite()
end)()
local park = fn(function(x, y)
  local d = math.sqrt((x - 10) ^ 2 + (y - 5) ^ 2)
  if d < 4 then return hash(x, y, 90) < 0.3 and 44 or 45 end
  if x == 10 and y > 8 and y < 13 then return 41 end
  if (x - 4) ^ 2 + (y - 11) ^ 2 < 7 then return 51 end
  if y == 13 and x >= 1 and x <= 14 then return 42 end
  if hash(x, y, 91) < 0.06 then return ({ 8, 10, 14, 7 })[1 + math.floor(hash(y, x, 92) * 4)] end
  return 47
end)
local school = (function()
  local c = canvas()
  c.box(1, 6, 14, 14, 54).box(0, 4, 15, 5, 53).box(6, 1, 9, 4, 54).box(7, 0, 8, 0, 10).box(7, 2, 8, 3, 7)
  c.windows(2, 8, 13, 9, 3, 2, 51, 51, 93).box(7, 11, 8, 14, 41).box(0, 15, 15, 15, 35)
  return c.sprite()
end)()
local clinic = (function()
  local c = canvas()
  c.box(1, 3, 14, 14, 7).box(1, 2, 14, 2, 38).box(6, 5, 9, 12, 8).box(3, 8, 12, 9, 8)
  c.box(2, 5, 3, 6, 51).box(12, 5, 13, 6, 51).box(0, 15, 15, 15, 35)
  return c.sprite()
end)()
local fire_station = (function()
  local c = canvas()
  c.box(1, 4, 14, 14, 54).box(0, 2, 15, 3, 53).box(2, 7, 7, 14, 33).box(9, 7, 13, 14, 33)
  c.box(3, 9, 6, 9, 37).box(10, 9, 12, 9, 37).box(11, 0, 12, 2, 8).box(0, 15, 15, 15, 35)
  return c.sprite()
end)()
local police = (function()
  local c = canvas()
  c.box(1, 4, 14, 14, 49).box(0, 2, 15, 3, 48).box(6, 0, 9, 1, 12).box(3, 6, 5, 8, 51).box(10, 6, 12, 8, 51)
  c.box(6, 10, 9, 14, 7).box(7, 6, 8, 7, 10).box(0, 15, 15, 15, 35)
  return c.sprite()
end)()
local stadium = fn(function(x, y)
  local d = ((x - 7.5) / 7.5) ^ 2 + ((y - 7.5) / 6.5) ^ 2
  if d > 1 then return -1 end
  if d > 0.62 then return (x + y) % 2 == 0 and 39 or 37 end
  if d > 0.5 then return 38 end
  if x == 7 or x == 8 then return 7 end
  return hash(x, y, 94) < 0.3 and 46 or 47
end)
local function flame(seed)
  return fn(function(x, y)
    local w = (y - 2) * 0.45 + hash(y, seed, 95) * 2
    local dx = math.abs(x - 7.5)
    if y < 2 or dx > w then return -1 end
    if dx < w * 0.35 and y > 8 then return 10 end
    if dx < w * 0.7 then return 9 end
    return 8
  end)
end
local dozer = (function()
  local c = canvas()
  c.box(4, 5, 11, 10, 10).box(6, 2, 10, 5, 58).box(7, 3, 9, 4, 51).box(1, 6, 2, 12, 37).box(3, 8, 3, 8, 37)
  c.box(4, 11, 13, 14, 33).box(5, 12, 12, 13, 36)
  return c.sprite()
end)()
local truck = fn(function(x, y)
  if y < 2 or y > 9 or x > 9 then return -1 end
  if y >= 8 then return (x == 2 or x == 7) and 33 or -1 end
  if y == 2 and (x == 3 or x == 4) then return 12 end
  if y >= 3 and x >= 6 and y <= 5 then return 51 end
  return 8
end)
local nopower = fn(function(x, y)
  if (x - 12) ^ 2 + (y - 3) ^ 2 > 10 then return -1 end
  if (x == 12 and y >= 1 and y <= 4) or (x == 11 and y == 3) or (x == 13 and y == 2) or (x == 12 and y == 5) then return 0 end
  return 10
end)

return {
  cart = "brightmoor",
  rows = 5,
  sprites = {
    [0] = grass, [1] = water, [2] = trees, [3] = water2,
    [4] = road(true, false), [5] = road(false, true), [6] = road(true, true), [7] = rubble,
    [8] = lot(11), [9] = house(), [10] = houses(), [11] = flats(),
    [12] = lot(12), [13] = shop(), [14] = shops(), [15] = tower(),
    [16] = lot(10), [17] = workshop(), [18] = factory(), [19] = plant_big(),
    [20] = power_plant, [21] = power_line, [22] = water_tower, [23] = park,
    [24] = school, [25] = clinic, [26] = fire_station, [27] = police,
    [28] = stadium, [29] = flame(1), [30] = flame(2), [31] = dozer,
    [32] = truck, [34] = nopower,
  },
}
