-- Pixel art for Ages of Ember (CC BY 4.0).
-- 0-7 terrain (ocean, coast, grass, plains, forest, hills, mountain, desert); 8-13 cities (village, town)
-- per civ; 16-33 units (settler, warrior, archer, horseman, swordsman, knight) per civ; 34-37 spire, battle, fog, shield.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local ocean = fn(function(x, y)
  local h = hash(x, y // 2, 81)
  if (x + y * 3) % 11 == 0 and h < 0.5 then return 51 end
  return h < 0.3 and 49 or 28
end)
local coast = fn(function(x, y)
  local h = hash(x, y, 82)
  if (x * 2 + y) % 9 == 0 and h < 0.4 then return 51 end
  return h < 0.3 and 12 or 50
end)
local grass = fn(function(x, y)
  local h = hash(x, y, 83)
  if h < 0.07 then return 26 end
  return h < 0.4 and 46 or 47
end)
local plains = fn(function(x, y)
  local h = hash(x, y, 84)
  if h < 0.1 then return 57 end
  if (x + y) % 5 == 0 and h < 0.5 then return 56 end
  return h < 0.5 and 58 or 23
end)
local function tree(x, y, cx, cy)
  local dx, dy = x - cx, y - cy
  if dy >= 2 and dy <= 3 and dx == 0 then return 40 end
  if math.abs(dx) + math.max(dy, 0) <= 2 and dy >= -3 and dy <= 1 then
    return (dx < 0 or dy < -1) and 46 or 45
  end
end
local forest = fn(function(x, y)
  local c = tree(x, y, 4, 4) or tree(x, y, 11, 3) or tree(x, y, 8, 10) or tree(x, y, 3, 12) or tree(x, y, 13, 12)
  if c then return c end
  return hash(x, y, 85) < 0.3 and 45 or 46
end)
local hills = fn(function(x, y)
  local d1 = (x - 5) ^ 2 / 25 + (y - 10) ^ 2 / 16
  local d2 = (x - 12) ^ 2 / 16 + (y - 8) ^ 2 / 12
  if d1 < 1 then return x < 5 and 57 or 56 end
  if d2 < 1 then return x < 12 and 57 or 56 end
  return hash(x, y, 86) < 0.4 and 46 or 47
end)
local mountain = fn(function(x, y)
  if y >= 2 and math.abs(x - 8) <= (y - 2) * 0.62 + 0.5 then
    if y < 6 and math.abs(x - 8) <= (y - 2) * 0.62 then return 39 end
    return x < 8 and 37 or 35
  end
  return hash(x, y, 87) < 0.5 and 56 or 22
end)
local desert = fn(function(x, y)
  local h = hash(x, y, 88)
  if (x + (y // 3) * 2) % 7 == 0 then return 57 end
  return h < 0.3 and 43 or 58
end)

local function city(team, rows)
  return text(rows, { ["."] = -1, k = 0, w = 39, g = 37, d = 35, R = 53, B = 40, y = 10, f = team })
end
local VILLAGE = {
  "................",
  "................",
  "......f.........",
  "......ff........",
  ".....R..........",
  "....RRR.....R...",
  "...RRRRR...RRR..",
  "...wwwww..RRRRR.",
  "...wBwBw..wwwww.",
  "...wwwww..wBwyw.",
  ".R........wwwww.",
  "RRR.............",
  "wwwww...RRR.....",
  "wBwyw..wwwww....",
  "wwwww..wywBw....",
  "................",
}
local TOWN = {
  ".......f........",
  ".......ff.......",
  ".......g........",
  "......ggg.......",
  "..R...gyg...R...",
  ".RRR..ggg..RRR..",
  "RRRRR.gBg.RRRRR.",
  "wwwww.ggg.wwwww.",
  "wBwyw.ggg.wywBw.",
  "wwwww.ggg.wwwww.",
  "dddddddddddddddd",
  "dgdgdgdgdgdgdgdd",
  "ggggggggggggggg.",
  "gwwRRRwwwRRRwwg.",
  "gwyBwwyBwwyBwwg.",
  "ggggggggggggggg.",
}

local function unit(team, rows) -- skin s, team colour T, metal m, wood b, horse B
  return text(rows, { ["."] = -1, k = 0, s = 43, S = 42, T = team, m = 38, M = 36, b = 41, B = 40,
                      h = 55, H = 41, g = 46 })
end
local SETTLER = {
  "................",
  "......hhh.......",
  ".....hhhhh......",
  "......sss.......",
  "......sks.......",
  ".....TTTT.BBBB..",
  "....sTTTTsBbbB..",
  "....sTTTT.BbbB..",
  ".....TTTT.BBBB..",
  ".....BBBB..B....",
  ".....B..B.......",
  ".....B..B.......",
  ".....k..k.......",
  "................",
  "................",
  "................",
}
local WARRIOR = {
  "................",
  "......sss.......",
  ".....sssss......",
  ".....sksks......",
  "......sss....b..",
  ".....TTTTT..bb..",
  "....sTTTTTsbb...",
  "....sTTTTT.s....",
  ".....HHHHH......",
  ".....TTTTT......",
  ".....s...s......",
  ".....s...s......",
  ".....k...k......",
  "................",
  "................",
  "................",
}
local ARCHER = {
  "................",
  "......ggg.......",
  ".....ggggg......",
  "......sss....b..",
  "......sks...b.b.",
  ".....TTTTT.b..b.",
  "....sTTTTTsssss.",
  "....sTTTTT.b..b.",
  ".....HHHHH..b.b.",
  ".....TTTTT...b..",
  ".....s...s......",
  ".....s...s......",
  ".....k...k......",
  "................",
  "................",
  "................",
}
local HORSEMAN = {
  "................",
  ".....sss........",
  ".....sks........",
  "....TTTT.....m..",
  "...sTTTTs...m...",
  "....TTTT...m....",
  "..BBBBBBBBBB....",
  ".BBBBBBBBBBBBB..",
  "BB.BBBBBBBBB.BBk",
  "...BBBBBBBBB..BB",
  "...B.B...B.B....",
  "...B.B...B.B....",
  "...k.k...k.k....",
  "................",
  "................",
  "................",
}
local SWORDSMAN = {
  "................",
  "......mmm.......",
  ".....mMMMm......",
  ".....mskSm......",
  "......sss.....m.",
  ".....TTTTT...m..",
  "...mmTmmmTs.m...",
  "...mMTmmmT.k....",
  "...mmTTTTT......",
  ".....HHHHH......",
  ".....mm.mm......",
  ".....mm.mm......",
  ".....kk.kk......",
  "................",
  "................",
  "................",
}
local KNIGHT = {
  ".......T........",
  ".....mmTm.......",
  ".....mMMm....m..",
  ".....mkkm...m...",
  "....mmmmmm.m....",
  "...smTTTTmsk....",
  "....mTTTTm......",
  "..TTTTTTTTTTT...",
  ".TTTBBBBBBBTTT..",
  "TT.BBBBBBBBB.BBk",
  "...BBBBBBBBB..BB",
  "...B.B...B.B....",
  "...k.k...k.k....",
  "................",
  "................",
  "................",
}
local spire = text({
  ".......y........",
  "......yYy.......",
  ".......o........",
  "......ooo.......",
  "......oRo.......",
  "......ooo.......",
  ".....ooRoo......",
  ".....ooooo......",
  ".....oRoRo......",
  "....ooooooo.....",
  "....ooRoRoo.....",
  "...ooooooooo....",
  "...oRoRoRoRo....",
  "..ooooooooooo...",
  ".ggggggggggggg..",
  "................",
}, { ["."] = -1, y = 10, Y = 7, o = 57, R = 25, g = 37 })
local battle = fn(function(x, y)
  local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 89) * 3
  if d < 2.5 then return 7 end
  if d < 4.5 then return 10 end
  if d < 6.5 then return 25 end
  return -1
end)
local fog = fn(function(x, y) return hash(x, y, 90) < 0.5 and 32 or 0 end)
local shield = text({
  "................",
  "..bbbbbbbbbbbb..",
  "..bTTTTTTTTTTb..",
  "..bTTTTTTTTTTb..",
  "..bTTTyyTTTTTb..",
  "..bTTyyyyTTTTb..",
  "..bTTTyyTTTTTb..",
  "...bTTTTTTTTb...",
  "...bTTTTTTTTb...",
  "....bTTTTTTb....",
  ".....bTTTTb.....",
  "......bTTb......",
  ".......bb.......",
  "................",
  "................",
  "................",
}, { ["."] = -1, b = 0, T = 7, y = 10 })

local sprites = {
  [0] = ocean, [1] = coast, [2] = grass, [3] = plains, [4] = forest, [5] = hills, [6] = mountain, [7] = desert,
  [34] = spire, [35] = battle, [36] = fog, [37] = shield,
}
local TEAMS = { 12, 8, 11 } -- you (blue), the Crimson Clans, the Jade League
for c, team in ipairs(TEAMS) do
  sprites[6 + c * 2] = city(team, VILLAGE)
  sprites[7 + c * 2] = city(team, TOWN)
  for t, rows in ipairs({ SETTLER, WARRIOR, ARCHER, HORSEMAN, SWORDSMAN, KNIGHT }) do
    sprites[16 + (c - 1) * 6 + t - 1] = unit(team, rows)
  end
end

return { cart = "ages_of_ember", rows = 5, sprites = sprites }
