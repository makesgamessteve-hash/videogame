-- Pixel art for Thistledown Farm (CC BY 4.0).
-- 0-7 ground; 8-13 farmer (down, up, right x2); 14-15 Wren; 16-23 crops; 24-31 items; 32-39 tools and things;
-- 37 sprinkler, 38 rain; 40 tree (2x2), 42 house (3x3), 45 chicken x2, 47 bin; 56 coop (2x2), 61 stall (2x2).
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, w = 7, W = 39, g = 37, G = 38, s = 42, S = 41, t = 43, h = 40, H = 4, r = 8, R = 53,
            b = 50, B = 49, n = 1, y = 10, Y = 58, o = 9, O = 57, e = 11, E = 46, f = 45, F = 44, p = 14, P = 61,
            a = 55, A = 41, c = 63, v = 51, l = 47, L = 26, m = 29, x = 52 }

-- ---- ground ----
local grass = fn(function(x, y)
  local h = hash(x, y, 11)
  if h < 0.06 then return 47 end
  if h < 0.14 then return 45 end
  return 46
end)
local flowers = fn(function(x, y)
  local h = hash(x, y, 12)
  if h < 0.05 then return 14 end
  if h < 0.09 then return 10 end
  if h < 0.17 then return 45 end
  return 46
end)
local function soil(base, dark)
  return fn(function(x, y)
    if y % 4 == 0 then return dark end
    return hash(x, y, 13) < 0.15 and dark or base
  end)
end
local path = fn(function(x, y) return hash(x // 2, y // 2, 14) < 0.2 and 22 or 15 end)
local water = fn(function(x, y)
  if (x + y * 3) % 11 == 0 and y % 4 == 1 then return 51 end
  return hash(x, y, 15) < 0.1 and 49 or 50
end)
local fence = fn(function(x, y)
  if (x == 3 or x == 12) and y >= 3 then return 41 end
  if y == 6 or y == 7 or y == 11 or y == 12 then return 42 end
  return -1
end)
local rock = fn(function(x, y)
  local d = ((x - 7.5) / 6) ^ 2 + ((y - 9) / 5) ^ 2
  if d > 1 then return -1 end
  if d > 0.75 then return 35 end
  return hash(x, y, 16) < 0.3 and 38 or 37
end)
local stump = fn(function(x, y)
  local d = ((x - 7.5) / 5) ^ 2 + ((y - 10) / 4) ^ 2
  if d > 1 then return -1 end
  if d < 0.35 then return y % 2 == 0 and 42 or 43 end
  return 41
end)

-- ---- the farmer: straw hat, blue overalls ----
local down1 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYY...",
  ".....tttttt.....",
  ".....tkttkt.....",
  ".....tttttt.....",
  "......tttt......",
  "....rbbbbbbr....",
  "...trbbbbbbrt...",
  "...t.bbbbbb.t...",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  ".....bb..bb.....",
  ".....HH..HH.....",
  "................",
}, K)
local down2 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYY...",
  ".....tttttt.....",
  ".....tkttkt.....",
  ".....tttttt.....",
  "......tttt......",
  "....rbbbbbbr....",
  "...trbbbbbbrt...",
  "...t.bbbbbb.t...",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  ".....HH..bb.....",
  ".........HH.....",
  "................",
}, K)
local up1 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYY...",
  ".....hhhhhh.....",
  ".....hhhhhh.....",
  ".....hhhhhh.....",
  "......tttt......",
  "....rrbbbbrr....",
  "...trbbbbbbrt...",
  "...t.bbbbbb.t...",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  ".....bb..bb.....",
  ".....HH..HH.....",
  "................",
}, K)
local up2 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYY...",
  ".....hhhhhh.....",
  ".....hhhhhh.....",
  ".....hhhhhh.....",
  "......tttt......",
  "....rrbbbbrr....",
  "...trbbbbbbrt...",
  "...t.bbbbbb.t...",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  ".....bb..HH.....",
  ".....HH.........",
  "................",
}, K)
local right1 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYYY..",
  ".....hhtttt.....",
  ".....hhttkt.....",
  ".....hhtttt.....",
  "......tttt......",
  ".....rbbbbr.....",
  ".....rbbbbrt....",
  ".....bbbbbb.....",
  ".....bbbbbb.....",
  "......bbbb......",
  "......bbbb......",
  "......HHHH......",
  "................",
}, K)
local right2 = text({
  "................",
  ".....YYYYYY.....",
  "....YOOOOOOY....",
  "...YYYYYYYYYYY..",
  ".....hhtttt.....",
  ".....hhttkt.....",
  ".....hhtttt.....",
  "......tttt......",
  ".....rbbbbr.....",
  "....trbbbbr.....",
  ".....bbbbbb.....",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  "....bb....bb....",
  "....HH....HH....",
  "................",
}, K)
-- Wren, the neighbour: red hair, green dress
local wren1 = text({
  "................",
  ".....RRRRRR.....",
  "....RrrrrrrR....",
  "....Rrttttr R...",
  "....RtkttktR....",
  "....RttttttR....",
  ".....tttttt.....",
  "......tttt......",
  "....EEEEEEEE....",
  "...tEeeEEeeEt...",
  "...t.EEEEEE.t...",
  "....EEEEEEEE....",
  "...EEEEEEEEEE...",
  "......tt.tt.....",
  ".....kk...kk....",
  "................",
}, { ["."] = -1, [" "] = -1, R = 53, r = 54, t = 43, k = 0, E = 46, e = 47 })
local wren2 = text({
  "................",
  ".....RRRRRR.....",
  "....RrrrrrrR....",
  "....RrttttrR....",
  "....RtkttktR....",
  "....RttttttR....",
  ".....ttxxtt.....",
  "......tttt......",
  "....EEEEEEEE....",
  "...tEeeEEeeEt...",
  "...t.EEEEEE.t...",
  "....EEEEEEEE....",
  "...EEEEEEEEEE...",
  "......tt.tt.....",
  ".....kk...kk....",
  "................",
}, { ["."] = -1, R = 53, r = 54, t = 43, k = 0, E = 46, e = 47, x = 8 })

-- ---- crops: sprout, then each crop young and ripe ----
local sprout = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "......e..e......",
  ".......ee.......",
  "........E.......",
  "........E.......",
  "......HHHHH.....",
  "................",
  "................",
  "................",
}, K)
local turnip_young = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  ".....e....e.....",
  "......e..e......",
  "....ee.ee.ee....",
  ".....eeEEee.....",
  "......eEEe......",
  ".......EE.......",
  ".......EE.......",
  ".....HHHHHH.....",
  "................",
  "................",
  "................",
}, K)
local turnip_ripe = text({
  "................",
  "................",
  "................",
  ".....e....e.....",
  "....ee.ee.ee....",
  ".....eeEEee.....",
  "......eEEe......",
  ".......EE.......",
  ".....wwwwww.....",
  "....wwwwwwww....",
  "....wppwwwww....",
  ".....pppwwww....",
  "......pppw......",
  "........H.......",
  "................",
  "................",
}, K)
local straw_young = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "....ee....ee....",
  "...eEEe..eEEe...",
  "...eEEEeeEEEe...",
  "....eEEEEEEe....",
  ".....eEwwEe.....",
  "......eEEe......",
  ".....HHHHHH.....",
  "................",
  "................",
  "................",
}, K)
local straw_ripe = text({
  "................",
  "................",
  "................",
  "................",
  "....ee....ee....",
  "...eEEe..eEEe...",
  "...eEEEeeEEEe...",
  "..rr.eEEEEe.rr..",
  ".rrrr.eEEe.rrrr.",
  ".ryrr..EE..ryrr.",
  "..rr...EE...rr..",
  ".....rr..rr.....",
  "....rrrrrryr....",
  ".....rr..rr.....",
  "................",
  "................",
}, K)
local pump_young = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "...ee......ee...",
  "..eEEe....eEEe..",
  "..eEEEeeeeEEEe..",
  "...eeEEEEEEee...",
  ".....eEyyEe.....",
  "......eEEe......",
  ".....HHHHHH.....",
  "................",
  "................",
  "................",
}, K)
local pump_ripe = text({
  "................",
  "................",
  "................",
  ".......EE.......",
  "........E.......",
  "....OOoooooOO...",
  "...OooooooooO...",
  "..OooOoooOoooO..",
  "..OooOoooOoooO..",
  "..OooOoooOoooO..",
  "..OooOoooOoooO..",
  "...OooOooOooO...",
  "....OOOOOOOO....",
  "................",
  "................",
  "................",
}, K)
local wilted = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "......a...a.....",
  ".......a.a......",
  "........a.......",
  "........a.......",
  "........a.......",
  "......HHHHH.....",
  "................",
  "................",
  "................",
}, K)

-- ---- items ----
local function seed_bag(c1, c2)
  return text({
    "................",
    "................",
    "......kkkk......",
    ".....SsssS......",
    "....SssssssS....",
    "....SssssssS....",
    "...SsssssssssS..",
    "...Ss" .. c1 .. c1 .. c1 .. c1 .. c1 .. "sssS..",
    "...Ss" .. c1 .. c2 .. c2 .. c2 .. c1 .. "sssS..",
    "...Ss" .. c1 .. c2 .. c2 .. c2 .. c1 .. "sssS..",
    "...Ss" .. c1 .. c1 .. c1 .. c1 .. c1 .. "sssS..",
    "...SssssssssssS.",
    "....SSSSSSSSSS..",
    "................",
    "................",
    "................",
  }, K)
end
local egg = text({
  "................",
  "................",
  "................",
  "................",
  ".......ww.......",
  "......wwww......",
  ".....wwwwWw.....",
  ".....wwwwWw.....",
  "....wwwwwwWw....",
  "....wwwwwwWw....",
  ".....wwwwWW.....",
  "......WWWW......",
  "................",
  "................",
  "................",
  "................",
}, K)
local fish = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "..........c.....",
  ".....ccccccc..c.",
  "...ccvvvvvvccc..",
  "..cvkvvvvvvvcc..",
  "..cvvvvvvvvvccc.",
  "...ccBBBBBBc..c.",
  ".....ccccccc....",
  "................",
  "................",
  "................",
  "................",
}, K)
local wood = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "...SSSSSSSSSs...",
  "..Ssssssssssst..",
  "..SsAsssssAsstt.",
  "..Ssssssssssst..",
  "...SSSSSSSSSs...",
  "...SSSSSSSSSs...",
  "..Ssssssssssst..",
  "..SssAsssAsstt..",
  "...SSSSSSSSSs...",
  "................",
  "................",
}, K)
local hay = fn(function(x, y)
  if y < 5 or y > 12 or x < 2 or x > 13 then return -1 end
  if y == 8 or y == 9 then return 41 end
  return hash(x, y, 17) < 0.3 and 57 or 58
end)

-- ---- tools ----
local hoe = text({
  "................",
  "................",
  "..........wWW...",
  ".........ww.W...",
  "..........W.....",
  ".........S......",
  "........S.......",
  ".......S........",
  "......S.........",
  ".....S..........",
  "....S...........",
  "...S............",
  "..S.............",
  "................",
  "................",
  "................",
}, K)
local can = text({
  "................",
  "................",
  "................",
  "......bbbbb.....",
  ".....b.....b....",
  "....bbbbbbbbb...",
  "....bBBBBBBBb..b",
  "....bBBBBBBBb.b.",
  "....bBBBBBBBbb..",
  "....bBBBBBBBb...",
  "....bBBBBBBBb...",
  "....bbbbbbbbb...",
  "................",
  "................",
  "................",
  "................",
}, K)
local axe = text({
  "................",
  "................",
  ".........wWWW...",
  "........wwWWWW..",
  "........wwSWW...",
  ".........S......",
  "........S.......",
  ".......S........",
  "......S.........",
  ".....S..........",
  "....S...........",
  "...S............",
  "................",
  "................",
  "................",
  "................",
}, K)
local rod = text({
  "................",
  ".............S..",
  "............S.w.",
  "...........S..w.",
  "..........S...w.",
  ".........S....w.",
  "........S.....w.",
  ".......S......w.",
  "......S.......r.",
  ".....S..........",
  "....S...........",
  "...k............",
  "..k.............",
  "................",
  "................",
  "................",
}, K)
local hand = text({
  "................",
  "................",
  "......t.t.......",
  ".....t.t.t.t....",
  ".....t.t.t.t....",
  ".....ttttttt....",
  "..tt.ttttttt....",
  "...tttttttt.....",
  "....tttttt......",
  ".....tttt.......",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)

-- ---- buildings and things ----
local tree = fn(function(x, y)
  if y >= 22 then return (x >= 13 and x <= 18) and (x == 13 and 40 or 41) or -1 end
  local d = ((x - 15.5) / 14) ^ 2 + ((y - 11) / 11) ^ 2
  if d > 1 then return -1 end
  local h = hash(x // 2, y // 2, 18)
  if d > 0.8 then return 44 end
  if h < 0.15 then return 47 end
  return h < 0.55 and 46 or 45
end, 2)
local house = fn(function(x, y)
  if y < 20 then -- roof
    local half = 22 - y
    if math.abs(x - 23.5) > 24 - (20 - y) * 1.2 then return -1 end
    return (y % 4 == 0) and 52 or 53
  end
  if x < 4 or x > 43 then return -1 end
  if x >= 20 and x <= 27 and y >= 33 then return (x == 20 or x == 27) and 41 or 55 end -- door
  if (x >= 8 and x <= 15 or x >= 32 and x <= 39) and y >= 25 and y <= 31 then
    return (x == 11 or x == 12 or x == 35 or x == 36 or y == 28) and 41 or 51 -- windows
  end
  return (x % 8 == 0) and 41 or 42
end, 3)
local chicken1 = text({
  "................",
  "................",
  "................",
  ".........rr.....",
  "........wwww....",
  "........wkwwo...",
  "........wwww....",
  "..ww....wwww....",
  "..wwwwwwwwww....",
  "..wWwwwwwwww....",
  "...wWWwwwww.....",
  "....wwwwwww.....",
  "......o..o......",
  "......o..o......",
  "................",
  "................",
}, K)
local chicken2 = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  ".........rr.....",
  "........wwww....",
  "..ww....wkwwo...",
  "..wwwwwwwwww....",
  "..wWwwwwwwww....",
  "...wWWwwwww.....",
  "....wwwwwww.....",
  "......o..o......",
  "......o..o......",
  "................",
  "................",
}, K)
local bin = text({
  "................",
  "................",
  "..SSSSSSSSSSSS..",
  ".SssssssssssssS.",
  ".SSSSSSSSSSSSSS.",
  ".SsAsssssssAssS.",
  ".SsssssssssssS..",
  ".SssssYYsssssS..",
  ".SssssYYsssssS..",
  ".SsAsssssssAssS.",
  ".SssssssssssssS.",
  ".SSSSSSSSSSSSSS.",
  "..k..........k..",
  "................",
  "................",
  "................",
}, K)
local coop = fn(function(x, y)
  if y < 12 then
    if math.abs(x - 15.5) > 4 + y * 1.1 then return -1 end
    return y % 3 == 0 and 52 or 54
  end
  if x < 2 or x > 29 then return -1 end
  if x >= 12 and x <= 19 and y >= 22 then return 32 end
  return (y % 4 == 0) and 41 or 7
end, 2)
local stall = fn(function(x, y)
  if y < 10 then return ((x // 4) % 2 == 0) and 8 or 7 end
  if y < 12 then return 41 end
  if x < 2 or x > 29 then return (y < 26 and (x == 1 or x == 30)) and 41 or -1 end
  if y >= 18 and y <= 21 then return 55 end
  if y > 21 then return 41 end
  return (x % 6 == 0) and 9 or ((x % 6 == 3) and 11 or -1)
end, 2)
local sprinkler = text({
  "................",
  "................",
  "................",
  "................",
  ".......cc.......",
  "...c..cvvc..c...",
  "....c.cvvc.c....",
  "......gGGg......",
  ".....gGggGg.....",
  ".....gGggGg.....",
  ".....ggggggg....",
  "......GGGG......",
  "................",
  "................",
  "................",
  "................",
}, K)
local rain = fn(function(x, y)
  if (x * 7 + y * 3) % 13 == 0 and y % 5 < 3 then return 51 end
  return -1
end)

return {
  cart = "thistledown_farm",
  rows = 9,
  sprites = {
    [0] = grass, [1] = flowers, [2] = soil(41, 40), [3] = soil(40, 16), [4] = path, [5] = water, [6] = fence, [7] = rock,
    [8] = down1, [9] = down2, [10] = up1, [11] = up2, [12] = right1, [13] = right2, [14] = wren1, [15] = wren2,
    [16] = sprout, [17] = turnip_young, [18] = turnip_ripe, [19] = straw_young, [20] = straw_ripe, [21] = pump_young,
    [22] = pump_ripe, [23] = wilted,
    [24] = seed_bag("w", "p"), [25] = seed_bag("r", "e"), [26] = seed_bag("O", "o"), [27] = egg, [28] = fish,
    [29] = wood, [30] = hay, [31] = stump,
    [32] = hoe, [33] = can, [34] = axe, [35] = rod, [36] = hand, [37] = sprinkler, [38] = rain,
    [40] = tree, [42] = house, [45] = chicken1, [46] = chicken2, [47] = bin,
    [56] = coop, [61] = stall,
  },
}
