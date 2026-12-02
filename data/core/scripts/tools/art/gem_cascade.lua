-- Pixel art for Gem Cascade (CC BY 4.0).
-- 0-5 the six gems, 6 colour bomb, 7 relic, 8 stone cell, 9 plain cell, 10/11 row and column
-- stripes (drawn over a gem), 12 cursor, 13/14 small star full/empty, 15 lock.
local lib = require("tools.art.lib")
local fn, text = lib.fn, lib.text

-- A faceted gem: shape(u, v) says what is inside (u, v from the centre); the inner table is the same
-- shape at half size. c = { outline, dark, mid, light, sparkle }.
local function gem(shape, c)
  local function inside(x, y) return shape(x - 7.5, y - 7.5) end
  return fn(function(x, y)
    if not inside(x, y) then return -1 end
    if not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1)) then return c[1] end
    local u, v = x - 7.5, y - 7.5
    if (x == 5 and y == 4) or (x == 4 and y == 5) or (x == 5 and y == 5) then return c[5] end
    if shape(u * 2, v * 2) then return (u + v < 0) and c[4] or c[3] end
    local d = u + v
    if d < -4 then return c[4] elseif d > 4 then return c[2] end
    return c[3]
  end)
end

local A = math.abs
local ruby = gem(function(u, v) return u * u + v * v <= 46 end, { 52, 53, 8, 30, 7 })
local topaz = gem(function(u, v) return A(u) <= 6.5 and A(v) <= 6.5 and A(u) + A(v) <= 10.5 end, { 20, 25, 9, 58, 7 })
local citrine = gem(function(u, v) return v >= -6.5 and v <= 6.5 and A(u) <= (v + 7) * 0.5 + 0.3 end, { 56, 57, 10, 23, 7 })
local emerald = gem(function(u, v) return A(v) <= 6 and A(u) + A(v) * 0.55 <= 7.2 end, { 44, 3, 11, 26, 7 })
local sapphire = gem(function(u, v) return A(u) + A(v) <= 7.5 end, { 48, 28, 12, 51, 7 })
local amethyst = gem(function(u, v) return A(u) <= 5.5 and A(v) <= 7 and A(u) + A(v) <= 9.5 end, { 18, 2, 14, 15, 7 })

local RAINBOW = { 8, 9, 10, 11, 12, 14 }
local bomb = fn(function(x, y)
  local u, v = x - 7.5, y - 7.5
  local r = u * u + v * v
  if r > 46 then return -1 end
  if r > 34 then return 0 end
  if r < 3 then return 7 end
  if r < 22 and r > 7 then
    local a = math.atan(v, u)
    return RAINBOW[math.floor((a + math.pi) / (2 * math.pi) * 6) % 6 + 1]
  end
  return (u + v < -2) and 35 or 33
end)

local relic = text({
  "................",
  "......kkkk......",
  ".....kYYYYk.....",
  "....kYyyyyYk....",
  "...kYyWyyyyYk...",
  "...kYyybbyyYk...",
  "...kYybBBbyYk...",
  "...kYyybbyyYk...",
  "....kYyyyyYk....",
  ".....kYyyYk.....",
  "......kYYk......",
  ".....kYyyYk.....",
  "....kYyyyyyk....",
  "....kkkkkkkk....",
  "................",
  "................",
}, { ["."] = -1, k = 56, Y = 57, y = 58, W = 7, b = 12, B = 51 })

local stone = fn(function(x, y)
  if x == 0 or y == 0 then return 33 end
  local h = lib.hash(x // 5, y // 4, 3)
  if (y % 4 == 0) or ((x + (y // 4) * 3) % 5 == 0) then return 34 end
  return h < 0.4 and 36 or (h < 0.8 and 37 or 38)
end)
local cell = fn(function(x, y)
  if x == 0 or y == 0 then return 48 end
  return ((x // 8 + y // 8) % 2 == 0) and 17 or 1
end)
local row_stripe = fn(function(x, y)
  if x < 3 or x > 12 then return -1 end
  if y == 6 or y == 9 then return 7 end
  if y == 7 or y == 8 then return (x % 3 == 0) and 7 or -1 end
  return -1
end)
local col_stripe = fn(function(x, y) return row_stripe.at(y, x) end)
local cursor = fn(function(x, y)
  local edge = x == 0 or x == 15 or y == 0 or y == 15
  local corner = (x < 5 or x > 10) and (y < 5 or y > 10)
  if edge and corner then return 10 end
  if (x == 1 or x == 14 or y == 1 or y == 14) and corner then return 0 end
  return -1
end)
local function star(full)
  local rows = {
    "...y...", "...y...", "yyyyyyy", ".yyyyy.", "..yyy..", ".yy.yy.", "y.....y" }
  return fn(function(x, y)
    if x > 6 or y > 6 then return -1 end
    local ch = rows[y + 1]:sub(x + 1, x + 1)
    if ch == "." then return -1 end
    return full and 10 or 35
  end)
end
local lock = text({
  "................",
  "................",
  "................",
  "......kkkk......",
  ".....k....k.....",
  ".....k....k.....",
  ".....k....k.....",
  "....gggggggg....",
  "....gGGGGGGg....",
  "....gGGkkGGg....",
  "....gGGkkGGg....",
  "....gGGGkGGg....",
  "....gGGGGGGg....",
  "....gggggggg....",
  "................",
  "................",
}, { ["."] = -1, k = 34, g = 36, G = 37 })

return {
  cart = "gem_cascade",
  rows = 2,
  sprites = {
    [0] = ruby, [1] = topaz, [2] = citrine, [3] = emerald, [4] = sapphire, [5] = amethyst, [6] = bomb, [7] = relic,
    [8] = stone, [9] = cell, [10] = row_stripe, [11] = col_stripe, [12] = cursor, [13] = star(true), [14] = star(false),
    [15] = lock,
  },
}
