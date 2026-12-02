-- Pixel art for Iron Mercs (CC BY 4.0).
-- 0-7 ground and cover; 8-11 the four mercs; 12-14 enemies (rifleman, sniper, commander); 16-19 effects.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, d = 33, D = 35, g = 37, w = 39, W = 7, r = 8, R = 24, m = 53, o = 9, y = 10,
            Y = 58, b = 12, B = 49, s = 42, S = 41, t = 43, a = 55, e = 11, E = 46, f = 45, F = 44, c = 63,
            p = 14, P = 61, h = 40, u = 22, U = 4, n = 1 }

local ground = fn(function(x, y)
  local h = hash(x, y, 61)
  if h < 0.08 then return 4 end
  if h < 0.2 then return 22 end
  return 15
end)
local grass = fn(function(x, y)
  local h = hash(x, y, 62)
  if h < 0.1 then return 47 end
  return h < 0.4 and 45 or 46
end)
local wall = fn(function(x, y)
  if y % 4 == 3 or (x + (y // 4) * 4) % 8 == 7 then return 33 end
  return hash(x // 8, y // 4, 63) < 0.5 and 36 or 37
end)
local crate = fn(function(x, y)
  if x < 2 or x > 13 or y < 3 or y > 14 then return -1 end
  if x == 2 or x == 13 or y == 3 or y == 14 or x == y or x == 17 - y then return 41 end
  return 55
end)
local sandbags = fn(function(x, y)
  if y < 7 or y > 14 then return -1 end
  local row = (y - 7) // 4
  local bx = (x + row * 3) % 6
  if bx == 0 or (y - 7) % 4 == 0 then return 41 end
  return 22
end)
local water = fn(function(x, y) return hash(x, y, 64) < 0.15 and 51 or 50 end)
local rubble = fn(function(x, y)
  local h = hash(x, y, 65)
  if h < 0.25 then return 36 end
  if h < 0.35 then return 33 end
  return 15
end)

local function soldier(helmet, body, mark)
  return text({
    "................",
    "......hhhh......",
    ".....hHHHHh.....",
    ".....hHHHHh.....",
    ".....hssssh.....",
    "......sksk......",
    "......ssss......",
    "....BBBBBBBB....",
    "...sBBBMBBBBs...",
    "...sBBBBBBBBs...",
    "...s.BBBBBB.kkkk",
    ".....BBBBBB.....",
    ".....aa..aa.....",
    ".....aa..aa.....",
    ".....kk..kk.....",
    "................",
  }, { ["."] = -1, h = 33, H = helmet, s = 42, k = 0, B = body, M = mark, a = 55 })
end

local function enemy(helmet, body, mark)
  return text({
    "................",
    "......hhhh......",
    ".....hHHHHh.....",
    ".....hrrrrh.....",
    ".....hssssh.....",
    "......ssss......",
    "....BBBBBBBB....",
    "...sBBBMBBBBs...",
    "...sBBBBBBBBs...",
    "kkkk.BBBBBB.s...",
    ".....BBBBBB.....",
    ".....BB..BB.....",
    ".....BB..BB.....",
    ".....kk..kk.....",
    "................",
    "................",
  }, { ["."] = -1, h = 32, H = helmet, s = 41, k = 0, B = body, M = mark, r = 8 })
end

local muzzle = fn(function(x, y)
  local d = math.abs(x - 8) + math.abs(y - 8) + hash(x, y, 66) * 2
  if d < 2 then return 7 end
  if d < 4 then return 10 end
  if d < 5.5 then return 9 end
  return -1
end)
local blood = fn(function(x, y)
  local d = math.sqrt((x - 8) ^ 2 + (y - 11) ^ 2) + hash(x, y, 67) * 3
  if d < 3 then return 24 end
  if d < 5.5 then return 53 end
  return -1
end)
local fallen = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "..hhh.BBBBBBB...",
  ".hHHHhBBBBBBBkk.",
  ".hsssBBBBBBBaaa.",
  "..ss.BBBBBBBaaa.",
  "................",
  "................",
}, { ["."] = -1, h = 32, H = 35, s = 41, k = 0, B = 36, a = 55 })
local boom = fn(function(x, y)
  local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 68) * 2.5
  if d < 3 then return 7 end
  if d < 5 then return 10 end
  if d < 7 then return 9 end
  return -1
end)

return {
  cart = "iron_mercs",
  rows = 3,
  sprites = {
    [0] = ground, [1] = grass, [2] = wall, [3] = crate, [4] = sandbags, [5] = water, [6] = rubble,
    [8] = soldier(46, 45, 11), [9] = soldier(28, 49, 12), [10] = soldier(57, 56, 10), [11] = soldier(13, 60, 14),
    [12] = enemy(36, 52, 8), [13] = enemy(36, 18, 14), [14] = enemy(58, 24, 10),
    [16] = muzzle, [17] = blood, [18] = fallen, [19] = boom,
  },
}
