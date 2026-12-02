-- Pixel art for Pitch Rush (CC BY 4.0).
-- Cells 0..15: the eight teams, two running frames each (team t at 2t, 2t+1), facing right.
-- 16, 17: your keeper; 18, 19: their keeper. 22, 23: the crowd. 24: the cup (32x32).
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- shirt, shorts, socks, hair, skin, trim
local KITS = {
  { 9, 7, 9, 41, 15, 7 },     -- Riverside Rockets
  { 8, 0, 8, 0, 43, 0 },      -- Northgate Foxes
  { 6, 33, 10, 20, 15, 10 },  -- Ironbridge Owls
  { 12, 1, 7, 4, 31, 7 },     -- Harbour Hawks
  { 10, 3, 10, 41, 15, 3 },   -- Meadow Lions
  { 61, 10, 61, 0, 43, 10 },  -- Volt City
  { 35, 0, 35, 0, 15, 7 },    -- Granite Bears
  { 11, 7, 11, 40, 42, 7 },   -- Dynamo Stars
}
local KEEPERS = { { 26, 0, 26, 41, 15, 0 }, { 34, 0, 36, 20, 43, 8 } }

-- a small player seen from the side and a little above, running to the right
local function player(kit, frame)
  local shirt, shorts, socks, hair, skin, trim = kit[1], kit[2], kit[3], kit[4], kit[5], kit[6]
  return fn(function(x, y)
    -- head
    if y >= 1 and y <= 5 and x >= 6 and x <= 10 then
      if y <= 2 or x <= 6 then return hair end
      if x == 9 and y == 3 then return 0 end
      return skin
    end
    -- body
    if y >= 6 and y <= 10 and x >= 5 and x <= 10 then
      if x == 7 and y >= 7 and y <= 9 then return trim end
      return shirt
    end
    -- arms swing with the stride
    local arm = frame == 0 and 4 or 11
    if y >= 7 and y <= 9 and x == arm then return skin end
    if y == 6 and (x == 4 or x == 11) then return shirt end
    -- shorts
    if y == 11 and x >= 5 and x <= 10 then return shorts end
    -- legs and boots
    if y >= 12 and y <= 14 then
      local l1, l2 = 5, 9
      if frame == 1 then l1, l2 = 7, 8 end
      if x == l1 or x == l2 then return y == 14 and 0 or (y == 12 and skin or socks) end
      if frame == 0 and y == 14 and (x == l1 - 1 or x == l2 + 1) then return 0 end
    end
    return -1
  end)
end

local function crowd(seed)
  return fn(function(x, y)
    local cx, row = x // 4, y // 5
    local px, py = x % 4, y % 5
    local h = hash(cx, row, seed)
    local shift = row % 2 == 1 and 2 or 0
    px = (x + shift) % 4
    if py <= 1 and px >= 1 and px <= 2 then return h < 0.3 and 41 or h < 0.6 and 15 or 43 end
    if py >= 2 then
      local shirt = ({ 8, 12, 10, 7, 9, 11, 14, 61 })[1 + math.floor(h * 8)]
      return px == 0 and 33 or shirt
    end
    return 33
  end)
end

local cup = fn(function(x, y)
  local cx = 15.5
  if y >= 2 and y <= 14 then
    local half = 11 - (y - 2) * 0.45
    if math.abs(x - cx) <= half then
      if x - cx < -half + 2 then return 59 end
      return x < cx and 58 or 57
    end
    if y >= 4 and y <= 10 and (math.abs(x - cx) - half) <= 4 and math.abs(x - cx) > half + 1 then
      local d = math.abs(math.abs(x - cx) - half - 2.5)
      if d <= 1 then return 57 end
    end
  end
  if y >= 15 and y <= 21 and math.abs(x - cx) <= 2 then return x < cx and 58 or 57 end
  if y >= 22 and y <= 24 and math.abs(x - cx) <= 7 then return 56 end
  if y >= 25 and y <= 29 and math.abs(x - cx) <= 9 then return y == 27 and 59 or 41 end
  return -1
end, 2)

local sprites = {}
for t, kit in ipairs(KITS) do
  sprites[(t - 1) * 2] = player(kit, 0)
  sprites[(t - 1) * 2 + 1] = player(kit, 1)
end
for k, kit in ipairs(KEEPERS) do
  sprites[14 + k * 2] = player(kit, 0)
  sprites[15 + k * 2] = player(kit, 1)
end
sprites[22], sprites[23] = crowd(1), crowd(2)
sprites[24] = cup

return { cart = "pitch_rush", rows = 5, sprites = sprites }
