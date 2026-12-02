-- Pixel art for Ashen Depths (CC BY 4.0).
-- 0-7 dungeon tiles; 8-11 hero (down x2, up, side); 12-13 merchant; 16-23 enemies; 24-31 items;
-- 32-39 effects; 40 the Ash King (2x2), 42 the Ash King casting (2x2).
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, d = 33, D = 35, g = 37, G = 38, w = 39, W = 7, r = 8, R = 24, m = 53, M = 52,
            o = 9, O = 25, y = 10, Y = 58, b = 12, B = 49, p = 61, P = 14, s = 42, S = 41, t = 43, a = 55,
            e = 11, E = 46, v = 51, c = 63, h = 40, n = 1, x = 54, u = 22, U = 6 }

-- ---- tiles ----
local floor = fn(function(x, y)
  if x % 8 == 0 or y % 8 == 0 then return 33 end
  local h = hash(x // 8, y // 8, 41)
  return hash(x, y, 42) < 0.12 and 33 or (h < 0.5 and 34 or 35)
end)
local wall = fn(function(x, y)
  if y >= 12 then return 32 end
  if y % 4 == 3 or (x + (y // 4) * 3) % 6 == 5 then return 32 end
  return hash(x // 6, y // 4, 43) < 0.5 and 21 or 16
end)
local function torch(on)
  return fn(function(x, y)
    if x >= 6 and x <= 9 and y >= 6 and y <= 11 then return 55 end
    if x >= 5 and x <= 10 and y >= 1 and y <= 5 then
      local d = math.abs(x - 7.5) + (5 - y) * 0.5 + (on and 0 or 1)
      if d < 1.5 then return 10 end
      if d < 2.8 then return 9 end
      if d < 3.6 then return 25 end
    end
    return wall.at(x, y)
  end)
end
local stairs = fn(function(x, y)
  local step = y // 3
  if x < 1 or x > 14 then return 32 end
  return (y % 3 == 0) and 32 or (step % 2 == 0 and 36 or 34)
end)
local door = fn(function(x, y)
  if x < 2 or x > 13 then return wall.at(x, y) end
  if x == 7 or x == 8 then return 40 end
  return (y % 5 == 0) and 40 or 41
end)
local bones_decor = fn(function(x, y)
  local base = floor.at(x, y)
  if (y == 10 and x >= 3 and x <= 10) or (y == 9 and (x == 3 or x == 10)) then return 39 end
  if x >= 11 and x <= 13 and y >= 6 and y <= 8 then return 38 end
  return base
end)
local lava = fn(function(x, y)
  local h = hash(x // 2, y // 2, 44)
  if h < 0.2 then return 10 end
  return h < 0.6 and 9 or 25
end)

-- ---- hero: a hooded fighter ----
local hero_down1 = text({
  "................",
  "......dddd......",
  ".....dGGGGd.....",
  ".....dGttGd.....",
  ".....dtktkd.....",
  "......tttt......",
  "....SSmmmmSS....",
  "...SSmMmmMmSS...",
  "...ts.mmmm.st...",
  "...t..mmmm..t...",
  ".....aaaaaa.....",
  ".....dd..dd.....",
  ".....dd..dd.....",
  ".....SS..SS.....",
  "................",
  "................",
}, K)
local hero_down2 = text({
  "................",
  "......dddd......",
  ".....dGGGGd.....",
  ".....dGttGd.....",
  ".....dtktkd.....",
  "......tttt......",
  "....SSmmmmSS....",
  "...SSmMmmMmSS...",
  "...ts.mmmm.st...",
  "...t..mmmm..t...",
  ".....aaaaaa.....",
  ".....dd..dd.....",
  "....dd....dd....",
  "....SS....SS....",
  "................",
  "................",
}, K)
local hero_up = text({
  "................",
  "......dddd......",
  ".....dGGGGd.....",
  ".....dGGGGd.....",
  ".....dGGGGd.....",
  "......dddd......",
  "....SSmmmmSS....",
  "...SSmmmmmmSS...",
  "...ts.mmmm.st...",
  "...t..mmmm..t...",
  ".....aaaaaa.....",
  ".....dd..dd.....",
  ".....dd..dd.....",
  ".....SS..SS.....",
  "................",
  "................",
}, K)
local hero_side = text({
  "................",
  "......dddd......",
  ".....dGGGGd.....",
  ".....dGGttd.....",
  ".....dGGtkd.....",
  "......dttt......",
  ".....SmmmmS.....",
  "....SSmMmmmS....",
  ".....SmmmmSt....",
  "......mmmm.t....",
  ".....aaaaaa.....",
  "......dd.dd.....",
  ".....dd...dd....",
  ".....SS...SS....",
  "................",
  "................",
}, K)
local merchant = text({
  "................",
  ".....YYYYYY.....",
  "....YppppppY....",
  "....pttttttp....",
  "....ptkttktp....",
  ".....tttttt.....",
  ".....ttuutt.....",
  "...pppppppppp...",
  "..ppPpppppPppp..",
  "..t.pppppppp.t..",
  "....pppppppp....",
  "....pppYYppp....",
  "...pppppppppp...",
  "...kk......kk...",
  "................",
  "................",
}, K)
local merchant2 = text({
  "................",
  ".....YYYYYY.....",
  "....YppppppY....",
  "....pttttttp....",
  "....ptkttktp....",
  ".....tttttt.....",
  ".....ttttttt....",
  "...pppppppppp...",
  "..ppPpppppPpppt.",
  "..t.pppppppp..t.",
  "....pppppppp....",
  "....pppYYppp....",
  "...pppppppppp...",
  "...kk......kk...",
  "................",
  "................",
}, K)

-- ---- enemies ----
local skel1 = text({
  "................",
  "......wwww......",
  ".....wWWWWw.....",
  ".....wkWkWw.....",
  ".....wWWWWw.....",
  "......wkkw......",
  ".......ww.......",
  "....wwwwwwww....",
  "...w.w.ww.w.w...",
  "...w.wwwwww.w...",
  "...g..w..w..g...",
  ".......ww.......",
  "......w..w......",
  ".....w....w.....",
  ".....ww...ww....",
  "................",
}, K)
local skel2 = text({
  "................",
  "......wwww......",
  ".....wWWWWw.....",
  ".....wkWkWw.....",
  ".....wWWWWw.....",
  "......wkkw......",
  ".......ww.......",
  "....wwwwwwww....",
  "...w.w.ww.w.w...",
  "...w.wwwwww.w...",
  "...g..w..w..g...",
  ".......ww.......",
  ".......w.w......",
  "......w...w.....",
  ".....ww...ww....",
  "................",
}, K)
local cultist1 = text({
  "................",
  "......MMMM......",
  ".....MmmmmM.....",
  ".....MmkkmM.....",
  ".....MmrrmM.....",
  "......mmmm......",
  "....MmmmmmmM....",
  "...MmmmmmmmmM...",
  "..o.MmmmmmmM....",
  ".oy.MmmmmmmM....",
  "..o..MmmmmM.....",
  ".....MmmmmM.....",
  "....MmmmmmmM....",
  "....MMMMMMMM....",
  "................",
  "................",
}, K)
local cultist2 = text({
  "................",
  "......MMMM......",
  ".....MmmmmM.....",
  ".....MmkkmM.....",
  ".....MmrrmM.....",
  "......mmmm......",
  "....MmmmmmmM....",
  "...MmmmmmmmmM...",
  "...yMmmmmmmM....",
  "..yWyMmmmmmM....",
  "...y.MmmmmM.....",
  ".....MmmmmM.....",
  "....MmmmmmmM....",
  "....MMMMMMMM....",
  "................",
  "................",
}, K)
local bat1 = text({
  "................",
  "................",
  "................",
  "..d..........d..",
  "..dd........dd..",
  "..ddd..dd..ddd..",
  "...dddddddddd...",
  "....ddrddrdd....",
  ".....dddddd.....",
  "......d..d......",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)
local bat2 = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  ".......dd.......",
  "....dddddddd....",
  "..ddddrddrdddd..",
  ".dd..dddddd..dd.",
  ".d....d..d....d.",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)
local brute1 = text({
  "................",
  ".....hhhhhh.....",
  "....hEEEEEEh....",
  "....hEkEEkEh....",
  "....hEEEEEEh....",
  "....hEwEEwEh....",
  "..hhhhhhhhhhhh..",
  ".hEEEEEEEEEEEEh.",
  ".hEEhEEEEEEhEEh.",
  ".hEh.hEEEEh.hEh.",
  ".gg..hEEEEh..gg.",
  ".....hEEEEh.....",
  "....hEh..hEh....",
  "....hEh..hEh....",
  "...hhhh..hhhh...",
  "................",
}, K)
local brute2 = text({
  "................",
  ".....hhhhhh.....",
  "....hEEEEEEh....",
  "....hEkEEkEh....",
  "....hEEEEEEh....",
  "....hEwEEwEh....",
  "..hhhhhhhhhhhh..",
  ".hEEEEEEEEEEEEh.",
  ".hEEhEEEEEEhEEh.",
  ".hEh.hEEEEh.hEh.",
  ".gg..hEEEEh..gg.",
  ".....hEEEEh.....",
  "...hEh....hEh...",
  "...hEh....hEh...",
  "..hhhh....hhhh..",
  "................",
}, K)

-- ---- items ----
local sword = text({
  "................",
  "............ww..",
  "...........wWw..",
  "..........wWw...",
  ".........wWw....",
  "........wWw.....",
  ".......wWw......",
  "..a...wWw.......",
  "...a.wWw........",
  "....aWw.........",
  ".....aa.........",
  "....a.aa........",
  "...a...a........",
  "..Y.............",
  "................",
  "................",
}, K)
local axe = text({
  "................",
  "........wwww....",
  ".......wWWWWw...",
  "......wWWWWWw...",
  "......wWWa.w....",
  ".......wwa......",
  ".........a......",
  "........a.......",
  ".......a........",
  "......a.........",
  ".....a..........",
  "....a...........",
  "...a............",
  "................",
  "................",
  "................",
}, K)
local armor = text({
  "................",
  "................",
  "...ggg....ggg...",
  "..gGGGg..gGGGg..",
  "..gGGGGggGGGGg..",
  "...gGGGGGGGGg...",
  "....gGGwwGGg....",
  "....gGGGGGGg....",
  "....gGGwwGGg....",
  "....gGGGGGGg....",
  "....gGGGGGGg....",
  ".....gggggg.....",
  "................",
  "................",
  "................",
  "................",
}, K)
local ring = text({
  "................",
  "................",
  "................",
  "................",
  "......cvc.......",
  ".....YYcYY......",
  "....Y.....Y.....",
  "...Y.......Y....",
  "...Y.......Y....",
  "...Y.......Y....",
  "....Y.....Y.....",
  ".....YYYYY......",
  "................",
  "................",
  "................",
  "................",
}, K)
local function potion(c1, c2)
  return text({
    "................",
    "................",
    "......aaaa......",
    ".......ww.......",
    ".......ww.......",
    "......wwww......",
    ".....w" .. c1 .. c1 .. c1 .. c1 .. "w.....",
    "....w" .. c1 .. c1 .. c2 .. c2 .. c1 .. c1 .. "w....",
    "....w" .. c1 .. c2 .. c2 .. c2 .. c2 .. c1 .. "w....",
    "....w" .. c1 .. c2 .. c2 .. c2 .. c2 .. c1 .. "w....",
    "....w" .. c1 .. c1 .. c2 .. c2 .. c1 .. c1 .. "w....",
    ".....wwwwwwww...",
    "................",
    "................",
    "................",
    "................",
  }, K)
end
local gold = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  ".......YYY......",
  ".....YyyyyY.....",
  "....YyYYYYyY....",
  "....YyyyyyyY....",
  "..YYYyyyyyyYY...",
  ".YyyyYYYYYYyyY..",
  ".YyYYyyyyyyYyY..",
  "..YYYYYYYYYYY...",
  "................",
  "................",
}, K)
local helm = text({
  "................",
  "................",
  "................",
  ".....gggggg.....",
  "....gGGGGGGg....",
  "...gGGwGGGGGg...",
  "...gGGGGGGGGg...",
  "...gGkkGGkkGg...",
  "...gGkkGGkkGg...",
  "...gGGGGGGGGg...",
  "....gg.gg.gg....",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)

-- ---- effects ----
local slash = fn(function(x, y)
  local d = math.sqrt((x - 2) ^ 2 + (y - 14) ^ 2)
  if d > 11 and d < 14 and x > y - 8 then return d < 12.5 and 7 or 51 end
  return -1
end)
local fireball = fn(function(x, y)
  local d = math.sqrt((x - 8) ^ 2 + (y - 8) ^ 2) + hash(x, y, 45) * 1.5
  if d < 2.5 then return 7 end
  if d < 4 then return 10 end
  if d < 5.5 then return 9 end
  if d < 6.5 then return 25 end
  return -1
end)
local firebolt = fn(function(x, y)
  local d = math.sqrt((x - 8) ^ 2 + (y - 8) ^ 2)
  if d < 2 then return 14 end
  if d < 3.5 then return 61 end
  return -1
end)
local blood = fn(function(x, y)
  local d = math.sqrt((x - 8) ^ 2 + (y - 10) ^ 2) + hash(x, y, 46) * 4
  if d < 3 then return 24 end
  if d < 6 then return 53 end
  if d < 7 then return 52 end
  return -1
end)
local pile = fn(function(x, y)
  if y < 9 then return -1 end
  local h = hash(x, y, 47)
  if h < 0.35 then return 39 end
  if h < 0.45 then return 6 end
  return -1
end)
local nova = fn(function(x, y)
  local d = math.sqrt((x - 15.5) ^ 2 + (y - 15.5) ^ 2)
  if d > 12 and d < 15 then return hash(x, y, 48) < 0.5 and 9 or 10 end
  return -1
end, 2)

-- ---- the Ash King ----
local king = fn(function(x, y)
  local cx = x - 15.5
  if y < 6 then -- crown
    if y >= 3 and math.abs(cx) < 7 then return (math.abs(cx) % 3 < 1) and 10 or 58 end
    if y < 3 and math.abs(cx) < 7 and math.abs(cx) % 3 < 1 then return 10 end
    return -1
  end
  if y < 14 then -- skull head
    if math.abs(cx) > 6 then return -1 end
    if y >= 8 and y <= 10 and (math.abs(cx + 3) < 1.5 or math.abs(cx - 3) < 1.5) then return 8 end
    return 38
  end
  if y < 28 then -- robe
    if math.abs(cx) > 4 + (y - 14) * 0.6 then return -1 end
    if math.abs(cx) < 1 then return 9 end
    return hash(x, y, 49) < 0.15 and 32 or 33
  end
  return math.abs(cx) < 11 and 32 or -1
end, 2)
local king_cast = fn(function(x, y)
  local c = king.at(x, y)
  if (y >= 14 and y <= 20) and (x <= 4 or x >= 27) then return hash(x, y, 50) < 0.5 and 9 or 10 end
  return c
end, 2)

return {
  cart = "ashen_depths",
  rows = 7,
  sprites = {
    [0] = floor, [1] = wall, [2] = torch(true), [3] = torch(false), [4] = stairs, [5] = door, [6] = bones_decor,
    [7] = lava,
    [8] = hero_down1, [9] = hero_down2, [10] = hero_up, [11] = hero_side, [12] = merchant, [13] = merchant2,
    [16] = skel1, [17] = skel2, [18] = cultist1, [19] = cultist2, [20] = bat1, [21] = bat2, [22] = brute1,
    [23] = brute2,
    [24] = sword, [25] = axe, [26] = armor, [27] = ring, [28] = potion("r", "R"), [29] = potion("b", "B"),
    [30] = gold, [31] = helm,
    [32] = slash, [33] = fireball, [34] = firebolt, [35] = blood, [36] = pile, [38] = nova,
    [40] = king, [42] = king_cast,
  },
}
