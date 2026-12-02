-- Pixel art for Deepdelve (CC BY 4.0).
-- 0-3 floor, wall, corridor, stairs (4-7 the same, remembered in the dark); 8 you; 9-16 monsters;
-- 17-21 potions; 22 scroll; 23-28 weapons and armour; 29 bread; 30 gold; 31 the Ember Heart;
-- 32 blood; 33 a hit; 34 an arrow; 35 fire; 36 bones; 37-38 a torch.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local function canvas()
  local g = {}
  for y = 0, 15 do
    g[y] = {}
    for x = 0, 15 do g[y][x] = -1 end
  end
  local c = {}
  function c.box(x0, y0, x1, y1, col)
    for y = y0, y1 do for x = x0, x1 do g[y][x] = col end end
    return c
  end
  function c.dot(x, y, col) g[y][x] = col; return c end
  function c.sprite() return fn(function(x, y) return g[y][x] end) end
  return c
end

-- the dark version of a tile: every colour one step toward black-blue
local DIM = { [37] = 34, [36] = 33, [35] = 33, [34] = 32, [33] = 32, [41] = 40, [42] = 41, [22] = 21, [5] = 17,
              [10] = 57, [9] = 56, [58] = 57, [39] = 36, [38] = 35, [0] = 0 }
local function dim(s) return fn(function(x, y) local c = s.at(x, y); return c < 0 and c or (DIM[c] or 33) end) end

local floor = fn(function(x, y)
  if x % 8 == 0 or y % 8 == 0 then return 33 end
  local h = hash(x, y, 101)
  if h < 0.1 then return 36 end
  return h < 0.55 and 35 or 34
end)
local wall = fn(function(x, y)
  local row = y // 4
  local bx = (x + (row % 2) * 4) % 8
  if y % 4 == 3 or bx == 7 then return 40 end
  if y % 4 == 0 then return 42 end
  return hash(x // 8, row, 102) < 0.5 and 41 or 22
end)
local corridor = fn(function(x, y)
  local h = hash(x, y, 103)
  if h < 0.15 then return 33 end
  if h < 0.25 then return 36 end
  return 34
end)
local stairs = fn(function(x, y)
  local c = floor.at(x, y)
  if x >= 2 and x <= 13 and y >= 2 and y <= 13 then
    local step = (y - 2) // 3
    if x < 2 + step * 3 then return c end
    if (y - 2) % 3 == 0 then return 39 end
    return 32 + step
  end
  return c
end)

local hero = text({
  "................",
  "......hhhh......",
  ".....hHHHHh.....",
  ".....hsssHh.....",
  ".....sksks......",
  "......ssss......",
  "....BBBBBBBB..w.",
  "...sBBBRBBBBs.w.",
  "...sBBBRBBBBs.w.",
  "...s.BBBBBB.sWW.",
  ".....BBBBBB...k.",
  ".....bbbbbb.....",
  ".....aa..aa.....",
  ".....aa..aa.....",
  "....kkk..kkk....",
  "................",
}, { ["."] = -1, h = 41, H = 42, s = 43, k = 32, B = 46, R = 57, b = 40, a = 34, w = 38, W = 37 })

local rat = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "........gggg....",
  "......gggggggg..",
  "..t..gggggggggr.",
  "..tt.gggggggkgee",
  "...ttgggggggggg.",
  ".....gg..gg..p..",
  ".....p...p......",
  "................",
  "................",
}, { ["."] = -1, g = 37, t = 14, k = 8, r = 14, e = 15, p = 14 })

local kobold = text({
  "................",
  "......gg.gg.....",
  ".....ggggggg....",
  ".....grgggrg..b.",
  ".....ggggggg..bb",
  "......gyyyg...b.",
  "....LLLLLLLL..b.",
  "...gLLLLLLLLggb.",
  "...g.LLLLLL...bb",
  "...g.LLLLLL...b.",
  ".....LLLLLL.....",
  ".....gg..gg.....",
  ".....gg..gg.....",
  "....ggg..ggg....",
  "................",
  "................",
}, { ["."] = -1, g = 26, r = 8, y = 10, L = 41, b = 42 })

local imp = text({
  "................",
  "....r......r....",
  "....rr....rr....",
  ".....rrrrrr.....",
  ".....ryrryr.....",
  ".....rrrrrr.....",
  "......rkkr......",
  "...wwrrrrrrww...",
  "..www.rrrr.www..",
  "..w...rrrr...w..",
  "......rrrr......",
  ".......rr...t...",
  "......r..r.tt...",
  ".....rr..rrt....",
  "................",
  "................",
}, { ["."] = -1, r = 24, y = 10, k = 0, w = 29, t = 54 })

local wolf = text({
  "................",
  "................",
  "................",
  "..........g..g..",
  "..........gggg..",
  "..........gygg..",
  ".t.......ggggkk.",
  ".tt..ggggggggg..",
  "..tgggggggggg...",
  "...ggggggggggg..",
  "...gGGGGGGGGgg..",
  "...gg.gg..gg.g..",
  "...gg.gg..gg.g..",
  "...k..k...k..k..",
  "................",
  "................",
}, { ["."] = -1, g = 37, G = 38, y = 10, k = 33, t = 36 })

local skeleton = text({
  "................",
  "......wwww......",
  ".....wwwwww.....",
  ".....wkwwkw.....",
  ".....wwwwww.....",
  "......wkkw......",
  ".......ww.......",
  "....wwwwwwww....",
  "...w.w.ww.w.w...",
  "...w.wwwwww.w.s.",
  "...w..w..w..wss.",
  ".......ww.....s.",
  "......w..w....s.",
  "......w..w......",
  ".....ww..ww.....",
  "................",
}, { ["."] = -1, w = 39, k = 0, s = 37 })

local orc = text({
  "................",
  ".....gggggg.....",
  "....gggggggg....",
  "....grgggrgg....",
  "....gggggggg....",
  "....gwkkkkwg....",
  ".....gggggg.....",
  "..ggMMMMMMMMgg..",
  "..ggMMMMMMMMgg.a",
  "..gg.MMMMMM.ggaa",
  "..gg.MMMMMM...a.",
  ".....bbbbbb...a.",
  ".....gg..gg.....",
  ".....gg..gg.....",
  "....kkk..kkk....",
  "................",
}, { ["."] = -1, g = 46, r = 8, w = 7, k = 0, M = 36, b = 40, a = 37 })

local mage = text({
  ".......p........",
  "......ppp.......",
  ".....ppppp......",
  "....ppppppp...o.",
  "....pkyykyp..ooo",
  ".....kkkkk....o.",
  "....ppppppp...w.",
  "...pppPPPppp..w.",
  "...p.ppPppp.pww.",
  ".....ppPppp...w.",
  ".....ppPppp...w.",
  "....ppPPPPpp..w.",
  "....ppppppppp.w.",
  "...ppppppppppp..",
  "................",
  "................",
}, { ["."] = -1, p = 60, P = 61, k = 0, y = 63, o = 8, w = 41 })

local guardian = text({
  "..f..........f..",
  "..ff..aaaa..ff..",
  "...faaaaaaaaf...",
  "...aAAAAAAAAa...",
  "...aAyAAAAyAa...",
  "...aAAAAAAAAa...",
  "..aaaaAAAAaaaa..",
  ".aaAAaaaaaaAAaa.",
  "aaAAAAhhhhAAAAaa",
  "aAAAAAhRRhAAAAAa",
  "aAA.AAhhhhAA.AAa",
  ".a..aAAAAAAa..a.",
  "....aAA..AAa....",
  "....aAA..AAa....",
  "...aaaa..aaaa...",
  "................",
}, { ["."] = -1, a = 52, A = 53, y = 10, h = 9, R = 8, f = 9 })

local function potion(col, light)
  local c = canvas()
  c.box(7, 3, 8, 5, 39).box(6, 2, 9, 2, 41).box(5, 6, 10, 6, 39).box(4, 7, 11, 13, col).box(5, 14, 10, 14, col)
  c.box(5, 6, 10, 6, 39).dot(5, 8, light).dot(5, 9, light).dot(6, 8, 7)
  return c.sprite()
end
local scroll = (function()
  local c = canvas()
  c.box(3, 4, 12, 11, 59).box(2, 3, 3, 12, 58).box(12, 3, 13, 12, 58)
  for y = 6, 9, 3 do c.box(5, y, 10, y, 41) end
  c.box(5, 7, 8, 7, 41)
  return c.sprite()
end)()
local function blade(len, wide, hilt)
  return fn(function(x, y)
    local d = x + y - 15
    if x - y == 0 and x >= 3 and x <= 4 then return hilt end
    if math.abs(x - (15 - y)) <= 0 then end
    -- the blade runs from the bottom left to the top right
    local along = x - 2
    local off = (15 - y) - x
    if along >= 2 and along <= len and math.abs(off) <= wide then return off == 0 and 39 or 38 end
    if along >= 0 and along < 2 and math.abs(off) <= 0 then return 41 end
    if along == 2 and math.abs(off) <= 2 then return hilt end
    return -1
  end)
end
local axe = (function()
  local c = canvas()
  for i = 0, 11 do c.dot(3 + i, 14 - i, 41) end
  c.box(9, 2, 13, 7, 38).box(10, 1, 12, 8, 37).dot(11, 4, 39).dot(12, 3, 39)
  return c.sprite()
end)()
local function armour(col, trim)
  local c = canvas()
  c.box(4, 3, 11, 13, col).box(2, 3, 4, 7, col).box(11, 3, 13, 7, col).box(6, 3, 9, 4, -1)
  c.box(4, 13, 11, 13, trim).box(7, 5, 8, 12, trim)
  return c.sprite()
end
local bread = (function()
  local c = canvas()
  c.box(3, 7, 12, 12, 42).box(4, 6, 11, 6, 42).box(4, 13, 11, 13, 41)
  c.box(5, 8, 5, 10, 43).box(8, 8, 8, 10, 43).box(11, 8, 11, 10, 43)
  return c.sprite()
end)()
local gold = fn(function(x, y)
  for _, p in ipairs({ { 6, 10 }, { 10, 10 }, { 8, 7 } }) do
    local d = (x - p[1]) ^ 2 + ((y - p[2]) * 1.6) ^ 2
    if d < 9 then return d < 3 and 59 or 58 end
    if d < 12 then return 57 end
  end
  return -1
end)
local heart = fn(function(x, y)
  local fx, fy = (x - 7.5) / 6, (y - 8) / 6
  local v = (fx * fx + fy * fy - 0.5) ^ 3 - fx * fx * fy * fy * fy * 0.9
  if v <= 0 then
    if (x - 5) ^ 2 + (y - 5) ^ 2 < 3 then return 7 end
    return hash(x, y, 104) < 0.3 and 9 or 8
  end
  if v < 0.02 then return 10 end
  return -1
end)
local blood = fn(function(x, y)
  local d = math.sqrt((x - 8) ^ 2 + ((y - 11) * 2) ^ 2) + hash(x, y, 105) * 3
  if d < 4 then return 53 end
  if d < 6 then return 24 end
  return -1
end)
local spark = fn(function(x, y)
  local dx, dy = math.abs(x - 7.5), math.abs(y - 7.5)
  if dx < 1 or dy < 1 then return (dx + dy < 4) and 7 or ((dx + dy < 7) and 10 or -1) end
  if math.abs(dx - dy) < 1 and dx < 5 then return 9 end
  return -1
end)
local arrow = fn(function(x, y)
  if y == 8 and x >= 2 and x <= 12 then return 41 end
  if (x == 13 and y == 8) or (x == 12 and (y == 7 or y == 9)) then return 38 end
  if x <= 3 and (y == 7 or y == 9) then return 7 end
  return -1
end)
local fire = fn(function(x, y)
  local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 106) * 3
  if d < 3 then return 10 end
  if d < 5 then return 9 end
  if d < 7 then return 8 end
  return -1
end)
local bones = (function()
  local c = canvas()
  c.box(3, 11, 12, 11, 39).box(4, 12, 11, 12, 38).box(2, 10, 3, 12, 39).box(12, 10, 13, 12, 39)
  c.box(9, 8, 12, 10, 39).dot(10, 9, 0).dot(12, 9, 0)
  return c.sprite()
end)()
local function torch(seed)
  return fn(function(x, y)
    if x >= 7 and x <= 8 and y >= 8 then return 41 end
    if y >= 6 and y <= 7 and x >= 6 and x <= 9 then return 37 end
    local w = (y - 0) * 0.35 + hash(y, seed, 107)
    local dx = math.abs(x - 7.5)
    if y < 6 and dx < w then return dx < w * 0.5 and 10 or 9 end
    return -1
  end)
end

return {
  cart = "deepdelve",
  rows = 5,
  sprites = {
    [0] = floor, [1] = wall, [2] = corridor, [3] = stairs,
    [4] = dim(floor), [5] = dim(wall), [6] = dim(corridor), [7] = dim(stairs),
    [8] = hero, [9] = rat, [10] = kobold, [11] = imp, [12] = wolf, [13] = skeleton, [14] = orc, [15] = mage,
    [16] = guardian, [17] = potion(8, 14), [18] = potion(12, 51), [19] = potion(11, 26), [20] = potion(10, 23),
    [21] = potion(61, 14), [22] = scroll, [23] = blade(6, 0, 57), [24] = blade(10, 1, 57), [25] = axe,
    [26] = armour(41, 55), [27] = armour(37, 35), [28] = armour(39, 58), [29] = bread, [30] = gold, [31] = heart,
    [32] = blood, [33] = spark, [34] = arrow, [35] = fire, [36] = bones, [37] = torch(1), [38] = torch(2),
  },
}
