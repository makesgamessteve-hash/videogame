-- Pixel art for Shadow Ledger (CC BY 4.0).
-- 0-3 mansion: floor in lamplight, floor in shadow, wall, bookcase; 4 locked door; 5 key; 6 loot; 7 a ledger page;
-- 8-9 the thief walking, 10-11 the thief in shadow; 12-13 a guard walking, 14 a guard knocked out; 15 the way out;
-- 16-19 docks: planks lit, planks in shadow, stone wall, crate; 20-21 water; 22 a coin; 23 the Shadow Ledger;
-- 24-27 vault: marble lit, marble in shadow, steel wall, deposit boxes; 30-31 eye open / shut (are you seen?);
-- 32 a smoke bomb; 33 a page not found yet; 40 the Ledger, big (2x2) for the title.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

-- shadow: every colour of a lit sprite turned to a darker one
local DARK = { [0] = 0, [1] = 0, [5] = 32, [6] = 34, [7] = 35, [8] = 52, [9] = 20, [10] = 56, [11] = 3, [12] = 28, [15] = 22,
               [20] = 16, [22] = 33, [32] = 0, [33] = 32, [34] = 33, [35] = 17, [36] = 17, [37] = 1, [38] = 1,
               [39] = 1, [40] = 16, [41] = 16, [42] = 21, [43] = 29, [49] = 48, [50] = 49, [52] = 16, [53] = 52,
               [55] = 16, [56] = 40, [57] = 56, [59] = 22 }
local function darker(s)
  return fn(function(x, y)
    local c = s.at(x, y)
    if c < 0 then return c end
    return DARK[c] or 32
  end)
end

-- floors
local planks = fn(function(x, y)
  if y % 4 == 3 then return 41 end
  if (x + (y // 4) * 5) % 16 == 0 then return 41 end
  return hash(x, y, 3) < 0.15 and 43 or 42
end)
local boards = fn(function(x, y)
  if x % 8 == 7 then return 33 end
  if (y + (x // 8) * 6) % 16 == 0 then return 33 end
  return hash(x, y, 5) < 0.2 and 55 or 22
end)
local marble = fn(function(x, y)
  if x == 0 or y == 0 then return 37 end
  local vein = math.abs(math.sin((x + y * 0.6) * 0.45) + math.sin(y * 0.3)) < 0.12
  return vein and 37 or (hash(x, y, 9) < 0.1 and 38 or 39)
end)

-- walls
local brick = fn(function(x, y)
  if y < 3 then return y == 0 and 43 or 42 end -- the top edge catches the light
  local row = (y - 3) // 4
  if (y - 3) % 4 == 3 or (x + row * 4) % 8 == 0 then return 33 end
  return hash(x, y, 1) < 0.2 and 53 or 20
end)
local stone = fn(function(x, y)
  if y < 2 then return 37 end
  if (y - 2) % 7 == 6 or (x + ((y - 2) // 7) * 5) % 10 == 0 then return 33 end
  return hash(x, y, 2) < 0.25 and 34 or 35
end)
local steel = fn(function(x, y)
  if y < 2 then return 38 end
  if x % 8 == 0 or y % 8 == 1 then return 34 end
  if (x % 8 == 2 or x % 8 == 6) and (y % 8 == 3 or y % 8 == 7) then return 38 end -- rivets
  return 36
end)

-- things that block the way
local bookcase = fn(function(x, y)
  if x == 0 or x == 15 or y == 0 or y == 15 or y == 5 or y == 10 then return 40 end
  local book = (x + (y // 5) * 3) % 5
  return ({ 53, 49, 27, 57, 60 })[book + 1]
end)
local crate = fn(function(x, y)
  if x == 0 or x == 15 or y == 0 or y == 15 then return 40 end
  if x == y or x == 15 - y or x == 1 or x == 14 or y == 1 or y == 14 then return 41 end
  return hash(x, y, 4) < 0.2 and 43 or 42
end)
local boxes = fn(function(x, y)
  if x % 5 == 0 or y % 5 == 0 then return 34 end
  if x % 5 == 2 and y % 5 == 2 then return 57 end
  return 37
end)
local function water(phase)
  return fn(function(x, y)
    local w = math.sin((x + phase * 4) * 0.8 + y * 0.9) + math.sin(y * 1.7 - x * 0.3)
    if w > 1.3 then return 51 end
    return w > 0.3 and 50 or 49
  end)
end

local door = fn(function(x, y)
  if x == 0 or x == 15 or y == 0 then return 40 end
  if y == 4 or y == 11 then return 35 end -- iron bands
  if x >= 10 and x <= 12 and y >= 6 and y <= 9 then return (x == 11 and y == 8) and 0 or 57 end -- the lock
  return (x % 4 == 0) and 40 or 41
end)

local K = { ["."] = -1, k = 0, d = 1, D = 17, f = 15, e = 0, r = 8, s = 37, b = 50, B = 49, y = 57, n = 33, l = 10,
            g = 58, G = 56, w = 7, p = 59, q = 22, h = 5 }

local thief_a = {
  "................", ".....kkkkk......", "....kdddddk.....", "...kdddddddk....", "...kddddfffk....",
  "...kdddfefek....", "...kddddfffk....", "....krrrrrk.....", "...kddddddddk...", "..kddddddddddk..",
  "..kdkddddddkdk..", "..kf.kddddk.fk..", ".....kddddk.....", "....kdk..kdk....", "....kdk..kdk....",
  "...kkkk..kkkk...",
}
local thief_b = {}
for i, r in ipairs(thief_a) do thief_b[i] = r end
thief_b[14] = ".....kdkkdk....."
thief_b[15] = "....kdk..kdk...."
thief_b[16] = "....kkk...kkk..."
thief_b[13] = ".....kddddk....."

local guard_a = {
  "................", ".....kkkkk......", "....ksssssk.....", "...kssssssskk...", "...kkkkkkkkk....",
  "....kfffefk.....", "....kffffk......", "....kbbbbk......", "...kbbbbbbk.....", "..kbbbyybbbk.ll.",
  "..kbkbbbbkbklgl.", "..kf.kbbbk.fkll.", ".....kbbbk......", "....kbk.kbk.....", "....knk.knk.....",
  "...kkkk.kkkk....",
}
local guard_b = {}
for i, r in ipairs(guard_a) do guard_b[i] = r end
guard_b[14] = ".....kbkbk......"
guard_b[15] = "....knk..knk...."
guard_b[16] = "...kkk....kkk..."

local ta, tb, ga = text(thief_a, K), text(thief_b, K), text(guard_a, K)
local knocked = fn(function(x, y) -- the guard lying on the floor
  if y < 4 then return -1 end
  return ga.at(y - 4 + 0, 15 - x)
end)

local key = fn(function(x, y)
  local dx, dy = x - 5, y - 8
  local r = dx * dx + dy * dy
  if r <= 12 and r >= 3 then return r > 9 and 56 or 58 end
  if y >= 7 and y <= 9 and x >= 8 and x <= 14 then return y == 9 and 56 or 58 end
  if (x == 11 or x == 13) and y >= 10 and y <= 11 then return 56 end
  return -1
end)
local loot = fn(function(x, y)
  for _, c in ipairs({ { 5, 10, 4 }, { 10, 10, 4 }, { 8, 6, 4 } }) do
    local dx, dy = x - c[1], (y - c[2]) * 1.6
    if dx * dx + dy * dy <= c[3] * c[3] then
      if dx * dx + dy * dy >= (c[3] - 1) * (c[3] - 1) then return 56 end
      return (dx + dy < -1) and 10 or 58
    end
  end
  return -1
end)
local page = fn(function(x, y)
  if x < 3 or x > 12 or y < 2 or y > 13 then return -1 end
  if x == 12 and y == 2 then return -1 end
  if x == 3 or x == 12 or y == 2 or y == 13 then return 43 end
  if y % 2 == 0 and y > 3 and y < 12 and x > 4 and x < (y == 10 and 9 or 11) then return 22 end
  return 59
end)
local page_gone = fn(function(x, y)
  if x < 3 or x > 12 or y < 2 or y > 13 then return -1 end
  if x == 3 or x == 12 or y == 2 or y == 13 then return 5 end
  return -1
end)
local exit = fn(function(x, y)
  if x <= 1 or x >= 14 or y <= 1 or y >= 14 then return (x + y) % 2 == 0 and 11 or 3 end -- a green frame
  if x == 2 or x == 13 then return 42 end
  if y % 4 == 0 then return 42 end -- ladder rungs into the dark
  return 0
end)
local coin = fn(function(x, y)
  local dx, dy = x - 7.5, y - 7.5
  local r = dx * dx + dy * dy
  if r > 16 then return -1 end
  if r > 9 then return 56 end
  return (dx + dy < 0) and 10 or 58
end)
local ledger = fn(function(x, y)
  if x < 2 or x > 13 or y < 3 or y > 13 then return -1 end
  if x == 2 or x == 3 then return 56 end -- the spine
  if y == 13 then return 59 end -- page edges
  if (x == 13 or y == 3) then return 57 end
  if x >= 7 and x <= 10 and y >= 6 and y <= 9 then return (x + y) % 2 == 0 and 57 or 32 end
  return 32
end)
local big_ledger = fn(function(x, y)
  if x < 2 or x > 29 or y < 4 or y > 28 then return -1 end
  if x <= 5 then return (y % 6 == 0) and 58 or 56 end
  if y >= 26 then return (x % 2 == 0) and 59 or 43 end
  if x == 29 or y == 4 or y == 25 then return 57 end
  local cx, cy = x - 17, y - 14
  if math.abs(cx) + math.abs(cy) <= 6 then
    return (math.abs(cx) + math.abs(cy) == 6 or (cx == 0 and cy == 0)) and 58 or 21
  end
  return hash(x, y, 7) < 0.08 and 33 or 32
end, 2)
local function eye(open)
  return fn(function(x, y)
    local dx, dy = x - 7.5, (y - 7.5) * 2.2
    if open then
      if dx * dx + dy * dy > 49 then return -1 end
      if dx * dx + dy * dy > 36 then return 0 end
      if (x - 7.5) ^ 2 + (y - 7.5) ^ 2 < 6 then return (x == 7 and y == 6) and 7 or 0 end
      return 10
    end
    if y == 8 and x >= 2 and x <= 13 then return 13 end
    if y == 9 and (x == 4 or x == 7 or x == 10) then return 13 end
    return -1
  end)
end
local smoke = fn(function(x, y)
  local dx, dy = x - 7.5, y - 9
  local r = dx * dx + dy * dy
  if r < 25 then return (dx + dy < -2) and 37 or 34 end
  if x == 8 and y >= 1 and y <= 3 then return 42 end
  if x == 9 and y == 1 then return 10 end
  return -1
end)

local mansion_floor, dock_floor, vault_floor = planks, boards, marble
return {
  cart = "shadow_ledger",
  rows = 7,
  sprites = {
    [0] = mansion_floor, [1] = darker(mansion_floor), [2] = brick, [3] = bookcase,
    [4] = door, [5] = key, [6] = loot, [7] = page,
    [8] = ta, [9] = tb, [10] = darker(ta), [11] = darker(tb),
    [12] = ga, [13] = text(guard_b, K), [14] = knocked, [15] = exit,
    [16] = dock_floor, [17] = darker(dock_floor), [18] = stone, [19] = crate,
    [20] = water(0), [21] = water(1), [22] = coin, [23] = ledger,
    [24] = vault_floor, [25] = darker(vault_floor), [26] = steel, [27] = boxes,
    [30] = eye(true), [31] = eye(false), [32] = smoke, [33] = page_gone,
    [40] = big_ledger,
  },
}
