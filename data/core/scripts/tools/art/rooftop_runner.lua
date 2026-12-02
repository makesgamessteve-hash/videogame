-- Pixel art for Rooftop Runner (CC BY 4.0).
-- 0-7 rooftop tiles; 8-13 the runner (stand, run x2, jump, wall, hurt); 16-23 enemies; 24-31 things.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, d = 33, D = 35, g = 37, w = 39, W = 7, r = 8, R = 53, o = 9, y = 10, Y = 58,
            b = 12, B = 49, c = 63, C = 62, p = 14, P = 61, s = 42, t = 43, h = 40, e = 11, v = 51, m = 52 }

local roof = fn(function(x, y)
  if y < 2 then return y == 0 and 38 or 36 end
  if y % 5 == 4 or (x + (y // 5) * 4) % 8 == 7 then return 33 end
  return hash(x // 8, y // 5, 31) < 0.5 and 34 or 35
end)
local wall = fn(function(x, y)
  if y % 5 == 4 or (x + (y // 5) * 4) % 8 == 7 then return 32 end
  return hash(x // 8, y // 5, 32) < 0.5 and 33 or 34
end)
local window = fn(function(x, y)
  if x >= 3 and x <= 12 and y >= 3 and y <= 12 then
    if x == 7 or x == 8 or y == 7 or y == 8 then return 33 end
    return hash(x // 6, y // 6, 33) < 0.6 and 58 or 59
  end
  return wall.at(x, y)
end)
local crate = fn(function(x, y)
  if x == 0 or y == 0 or x == 15 or y == 15 then return 36 end
  if x == y or x == 15 - y then return 37 end
  return 35
end)
local spikes = fn(function(x, y)
  if y < 8 then return -1 end
  local tip = (x % 4 == 1 or x % 4 == 2)
  if y < 11 then return tip and 63 or -1 end
  return y >= 14 and 34 or 62
end)
local spring = fn(function(x, y)
  if y < 9 then return -1 end
  if y == 9 or y == 10 then return x > 1 and x < 14 and 8 or -1 end
  if y >= 14 then return 37 end
  return (x + y) % 3 == 0 and 38 or -1
end)
local antenna = fn(function(x, y)
  if y < 3 then return (x >= 6 and x <= 9) and ((y + (x > 7 and 1 or 0)) % 2 == 0 and 8 or 24) or -1 end
  if x == 7 or x == 8 then return 38 end
  if y > 12 and x > 3 and x < 12 then return 36 end
  return -1
end)
local ledge = fn(function(x, y)
  if y > 4 then return -1 end
  return y == 0 and 38 or (y == 4 and 33 or 36)
end)

-- ---- the runner: hood up, orange scarf ----
local function runner(rows) return text(rows, K) end
local stand = runner({
  "................",
  "......pppp......",
  ".....pPPPPp.....",
  ".....pPttkp.....",
  ".....pPtttp.....",
  "......ooooo.....",
  ".....pPPPPPo....",
  "....tpPPPPp.....",
  "....t.pPPPp.....",
  "......pPPPp.....",
  "......BBBBB.....",
  "......BB.BB.....",
  "......BB.BB.....",
  "......BB.BB.....",
  ".....kkk.kkk....",
  "................",
})
local run1 = runner({
  "................",
  "......pppp......",
  ".....pPPPPp.....",
  ".....pPttkp.....",
  ".....pPtttp.....",
  "....ooooooo.....",
  "...o.pPPPPPt....",
  "....tpPPPPp.....",
  "......pPPPp.....",
  "......pPPPp.....",
  "......BBBBB.....",
  ".....BB..BBB....",
  "....BB.....BB...",
  "...BB.......kk..",
  "...kk...........",
  "................",
})
local run2 = runner({
  "................",
  "......pppp......",
  ".....pPPPPp.....",
  ".....pPttkp.....",
  ".....pPtttp.....",
  ".....ooooo......",
  "....tpPPPPPo....",
  ".....pPPPPpt....",
  "......pPPPp.....",
  "......pPPPp.....",
  "......BBBBB.....",
  "......BBBB......",
  ".......BB.......",
  ".......BBB......",
  "......kk.kk.....",
  "................",
})
local jump = runner({
  "................",
  "......pppp......",
  ".....pPPPPp...t.",
  ".....pPttkp..t..",
  ".....pPtttp.t...",
  "..ooooooooppp...",
  ".....pPPPPP.....",
  "....tpPPPPp.....",
  "...t..pPPPp.....",
  "......pPPPp.....",
  "......BBBBBBB...",
  ".....BB....BB...",
  "....BB.....kk...",
  "....kk..........",
  "................",
  "................",
})
local wallslide = runner({
  "................",
  ".......pppp.....",
  "......pPPPPp....",
  "......pkttPp....",
  "......ptttPp....",
  ".......ooooo....",
  "......pPPPPPt...",
  ".....tpPPPPp.t..",
  "......pPPPPp....",
  "......pPPPp.....",
  "......BBBBB.....",
  ".....BB..BB.....",
  ".....BB...BB....",
  "......kk..kk....",
  "................",
  "................",
})
local hurt = runner({
  "................",
  "................",
  "......pppp......",
  ".....pPPPPp.....",
  ".....pPkkkp.....",
  ".....pPtttp.....",
  "..t..ooooo..t...",
  "...tpPPPPPpt....",
  ".....pPPPPp.....",
  "......pPPPp.....",
  "......BBBBB.....",
  ".....BB...BB....",
  "....BB.....BB...",
  "....kk.....kk...",
  "................",
  "................",
})

-- ---- guards, drones, turrets ----
local guard1 = text({
  "................",
  ".....dddddd.....",
  "....dDDDDDDd....",
  "....dDvvvvDd....",
  ".....dssssd.....",
  ".....sskssk.....",
  "......ssss......",
  "....dddddddd....",
  "...dDDDyyDDDd...",
  "...sdDDDDDDds...",
  "...s.dDDDDd.s...",
  ".....dDDDDd.....",
  ".....dd..dd.....",
  ".....dd..dd.....",
  "....kkk..kkk....",
  "................",
}, K)
local guard2 = text({
  "................",
  ".....dddddd.....",
  "....dDDDDDDd....",
  "....dDvvvvDd....",
  ".....dssssd.....",
  ".....sskssk.....",
  "......ssss......",
  "....dddddddd....",
  "...dDDDyyDDDd...",
  "...sdDDDDDDds...",
  "...s.dDDDDd.s...",
  ".....dDDDDd.....",
  "....dd...dd.....",
  "...dd.....dd....",
  "...kk.....kk....",
  "................",
}, K)
local guard_out = text({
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
  "..y..y..........",
  "...dddd.dddddd..",
  "..dDvDDddDDyDDd.",
  "kkdDDDDdsDDDDDd.",
  ".dddddddddddddd.",
  "................",
}, K)
local guard_hit = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "...........m....",
  "..m.......mRm...",
  "..mmdd.dddRmd...",
  "..dDvmmmdDDyDDd.",
  "kkdDDDmRmDDDDDd.",
  ".mmmmmmmmmmmmmm.",
  "..mRRmmmmRRmm...",
  "................",
}, K)
local drone1 = text({
  "................",
  ".gg..........gg.",
  "..ddddd..ddddd..",
  ".....dd..dd.....",
  "......dddd......",
  ".....dDDDDd.....",
  "....dDrrrrDd....",
  "....dDrRRrDd....",
  "....dDrrrrDd....",
  ".....dDDDDd.....",
  "......dddd......",
  ".......dd.......",
  "......d..d......",
  "................",
  "................",
  "................",
}, K)
local drone2 = text({
  "................",
  "..gg........gg..",
  "..ddddd..ddddd..",
  ".....dd..dd.....",
  "......dddd......",
  ".....dDDDDd.....",
  "....dDyyyyDd....",
  "....dDyWWyDd....",
  "....dDyyyyDd....",
  ".....dDDDDd.....",
  "......dddd......",
  ".......dd.......",
  "......d..d......",
  "................",
  "................",
  "................",
}, K)
local turret = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "......dddd......",
  ".....dDDDDd.....",
  "kkkkkdDrrDd.....",
  "kgggkdDrrDd.....",
  "kkkkkdDDDDd.....",
  "......dddd......",
  ".....dDDDDd.....",
  "....dDDDDDDd....",
  "...dDDDDDDDDd...",
  "...dddddddddd...",
  "................",
}, K)
local bullet = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "......oyyyyo....",
  "......oyWWyo....",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)

-- ---- things ----
local chip = text({
  "................",
  "................",
  "................",
  "................",
  ".....c.c.c......",
  "....CCCCCCC.....",
  "...cCvvvvvCc....",
  "....CvccccvC....",
  "...cCvccccvCc...",
  "....CvvvvvvC....",
  "...cCCCCCCCCc...",
  ".....c.c.c......",
  "................",
  "................",
  "................",
  "................",
}, K)
local function flag(up)
  return fn(function(x, y)
    if x == 3 and y > 1 then return 38 end
    local top = up and 2 or 7
    if y >= top and y < top + 5 and x > 3 and x < 13 - (y - top) then return 11 end
    return y == 15 and x < 8 and 36 or -1
  end)
end
local spark = text({
  "................",
  "................",
  "................",
  ".......y........",
  "...y...y...y....",
  "....y..y..y.....",
  ".....yyWyy......",
  "..yyyyWWWyyyy...",
  ".....yyWyy......",
  "....y..y..y.....",
  "...y...y...y....",
  ".......y........",
  "................",
  "................",
  "................",
  "................",
}, K)

return {
  cart = "rooftop_runner",
  rows = 4,
  sprites = {
    [0] = roof, [1] = wall, [2] = window, [3] = crate, [4] = spikes, [5] = spring, [6] = antenna, [7] = ledge,
    [8] = stand, [9] = run1, [10] = run2, [11] = jump, [12] = wallslide, [13] = hurt,
    [16] = guard1, [17] = guard2, [18] = guard_out, [19] = guard_hit, [20] = drone1, [21] = drone2, [22] = turret,
    [23] = bullet,
    [24] = chip, [25] = flag(false), [26] = flag(true), [27] = spark,
  },
}
