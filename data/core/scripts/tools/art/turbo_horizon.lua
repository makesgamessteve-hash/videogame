-- Pixel art for Turbo Horizon (CC BY 4.0). Cars are 32x16 (two cells side by side): 0/2/4 your car
-- straight, turning left and right; 6, 8, 10, 12, 14 the rivals. 2x2 scenery: 16 palm, 18 parasol,
-- 20 cactus, 22 rock, 32 pine, 34 snowman, 36 left sign, 38 right sign, 48 lamp, 50 billboard, 52 snowy rock.
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- A car seen from behind, x 0..31, y 0..15; lean -1 / 0 / 1 shifts the roof when it turns.
local function car_px(x, y, body, dark, lean)
  local rx = x - lean * 3
  if y <= 1 then return (rx >= 3 and rx <= 28) and dark or -1 end
  if y == 2 then return (rx == 6 or rx == 7 or rx == 24 or rx == 25) and 33 or -1 end
  if y <= 6 then
    local inset = 9 - (y - 3)
    if rx < inset or rx > 31 - inset then return -1 end
    if rx == inset or rx == 31 - inset or y == 3 then return body end
    return (rx + y) % 7 == 0 and 51 or 49
  end
  if y >= 11 and ((x >= 1 and x <= 6) or (x >= 25 and x <= 30)) then
    return (y == 13 and (x == 3 or x == 4 or x == 27 or x == 28)) and 35 or 0
  end
  if y <= 11 and x >= 2 and x <= 29 then
    if (y == 8 or y == 9) and ((x >= 3 and x <= 7) or (x >= 24 and x <= 28)) then return y == 8 and 8 or 24 end
    if (y == 9 or y == 10) and x >= 13 and x <= 18 then return 7 end
    if y == 7 then return x % 2 == 0 and body or dark end
    return body
  end
  if y == 12 and x >= 7 and x <= 24 then return 33 end
  if y >= 13 and x >= 7 and x <= 24 then return y == 15 and -1 or 32 end
  return -1
end

local function car(cells, at, body, dark, lean)
  cells[at] = fn(function(x, y) return car_px(x, y, body, dark, lean) end)
  cells[at + 1] = fn(function(x, y) return car_px(x + 16, y, body, dark, lean) end)
end

local palm = fn(function(x, y)
  for _, f in ipairs({ { -1, 2 }, { -0.7, 4 }, { 1, 2 }, { 0.7, 4 }, { -0.3, 6 }, { 0.35, 6 } }) do
    for i = 0, 20 do
      local t = i / 20
      local fx, fy = 16 + f[1] * 13 * t, 8 - f[2] * t + 9 * t * t
      if math.abs(x - fx) < 1.1 and math.abs(y - fy) < 1.1 - t * 0.5 then
        return hash(x, y, 3) < 0.3 and 27 or (t > 0.6 and 46 or 11)
      end
    end
  end
  local tx = 15 + math.floor((31 - y) * (31 - y) / 160)
  if y >= 8 and (x == tx or x == tx + 1 or x == tx + 2) then return (y % 3 == 0) and 41 or 42 end
  if math.abs(x - 16) <= 2 and y >= 7 and y <= 10 then return 4 end
  return -1
end)

local parasol = fn(function(x, y)
  if y >= 4 and y <= 11 then
    local half = (y - 3) * 2
    if math.abs(x - 15.5) <= half then return ((x + 1) // 4) % 2 == 0 and 8 or 7 end
  end
  if y == 12 and x >= 2 and x <= 29 then return 24 end
  if (x == 15 or x == 16) and y > 12 then return 37 end
  if y >= 27 and x >= 4 and x <= 13 then return y == 27 and 12 or (x == 4 or x == 13) and 41 or -1 end
  return -1
end)

local cactus = fn(function(x, y)
  local function stalk(cx, top, bottom, w)
    return y >= top and y <= bottom and math.abs(x - cx) <= w
  end
  local hit = stalk(15.5, 2, 31, 2.5) or stalk(7.5, 8, 18, 1.5) or stalk(24.5, 5, 15, 1.5)
    or (y >= 17 and y <= 19 and x >= 7 and x <= 15) or (y >= 14 and y <= 16 and x >= 16 and x <= 24)
  if not hit then return -1 end
  if y == 2 or (x + y) % 5 == 0 then return 47 end
  return (x % 3 == 0) and 45 or 46
end)

local function rock_px(x, y, snow)
  local d = ((x - 15.5) / 14) ^ 2 + ((y - 31) / 16) ^ 2 + hash(x // 2, y // 2, 7) * 0.12
  if d > 1 then return -1 end
  if snow and y < 22 - math.abs(x - 15.5) * 0.3 then return hash(x, y, 9) < 0.15 and 39 or 7 end
  if x + y < 30 then return 37 end
  return hash(x, y, 8) < 0.25 and 34 or 36
end
local rock = fn(function(x, y) return rock_px(x, y, false) end)
local snowrock = fn(function(x, y) return rock_px(x, y, true) end)

local pine = fn(function(x, y)
  if y >= 27 then return (x >= 14 and x <= 17) and 41 or -1 end
  for tier = 0, 2 do
    local top, bottom = 1 + tier * 8, 12 + tier * 8
    if y >= top and y <= bottom then
      local half = (y - top) * (6 + tier * 2) / (bottom - top) + 1
      if math.abs(x - 15.5) <= half then
        if y == bottom or math.abs(x - 15.5) > half - 1.2 then return 7 end
        return hash(x, y, 11) < 0.2 and 45 or 44
      end
    end
  end
  return -1
end)

local snowman = fn(function(x, y)
  local function ball(cx, cy, r) return (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r end
  if y <= 4 and x >= 12 and x <= 19 then return y == 4 and 8 or 0 end
  if ball(15.5, 9, 5) then
    if (x == 13 or x == 18) and y == 8 then return 0 end
    if y == 11 and x >= 15 and x <= 18 then return 9 end
    return 7
  end
  if y >= 13 and y <= 14 and x >= 10 and x <= 22 then return 8 end
  if ball(15.5, 23, 8) then
    if x == 15 and (y == 18 or y == 21 or y == 24) then return 0 end
    return hash(x, y, 12) < 0.1 and 39 or 7
  end
  return -1
end)

local function sign(dir)
  return fn(function(x, y)
    if y >= 22 then return (x == 6 or x == 7 or x == 24 or x == 25) and 37 or -1 end
    if y < 4 or x < 1 or x > 30 then return -1 end
    if y == 4 or y == 21 or x == 1 or x == 30 then return 0 end
    for k = 0, 2 do
      local tip = 6 + k * 8
      local off = math.abs(y - 12.5) * 0.7
      local cx = dir < 0 and tip + off or 31 - tip - off
      if math.abs(x - cx) < 1.6 then return 0 end
    end
    return 10
  end)
end

local lamp = fn(function(x, y)
  if (x == 20 or x == 21) and y >= 3 then return x == 20 and 37 or 36 end
  if (y == 3 or y == 4) and x >= 9 and x <= 21 then return 36 end
  if y >= 5 and y <= 6 and x >= 7 and x <= 13 then return y == 5 and 37 or 10 end
  if y >= 7 and y <= 10 and math.abs(x - 10) < (y - 5) * 1.3 then return y == 7 and 59 or 58 end
  return -1
end)

local billboard = fn(function(x, y)
  if y >= 20 then return (x == 5 or x == 6 or x == 25 or x == 26) and 36 or -1 end
  if y < 2 then return -1 end
  if y == 2 or y == 19 or x == 0 or x == 31 then return 33 end
  local band = (x + y // 2) // 5 % 3
  if y >= 8 and y <= 13 and x >= 4 and x <= 27 then return (x // 2 + y) % 4 == 0 and 7 or 63 end
  return band == 0 and 61 or band == 1 and 14 or 60
end)

local sprites = {
  [16] = palm, [18] = parasol, [20] = cactus, [22] = rock,
  [32] = pine, [34] = snowman, [36] = sign(-1), [38] = sign(1),
  [48] = lamp, [50] = billboard, [52] = snowrock,
}
for _, s in ipairs({ 16, 18, 20, 22, 32, 34, 36, 38, 48, 50, 52 }) do sprites[s].size = 2 end
car(sprites, 0, 9, 4, 0)
car(sprites, 2, 9, 4, -1)
car(sprites, 4, 9, 4, 1)
car(sprites, 6, 8, 24, 0)
car(sprites, 8, 12, 28, 0)
car(sprites, 10, 10, 57, 0)
car(sprites, 12, 11, 27, 0)
car(sprites, 14, 14, 2, 0)

return { cart = "turbo_horizon", rows = 8, sprites = sprites }
