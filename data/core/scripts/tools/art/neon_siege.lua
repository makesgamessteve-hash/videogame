-- Pixel art for Neon Siege (CC BY 4.0). Cells: 0-14 walls, floors and ceilings; 16-23 enemies;
-- 24-31 pickups; 32-39 effects; 40/42/44/46 first-person weapons and flash (2x2); 56/58/60 the Warden (2x2).
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, D = 32, d = 34, g = 36, G = 37, l = 38, w = 39, W = 7, r = 8, R = 24, m = 53, M = 52,
            o = 9, O = 25, y = 10, Y = 58, b = 12, B = 50, n = 49, p = 61, P = 14, c = 63, C = 62, s = 42, S = 41,
            t = 43, a = 55, A = 4, e = 11, E = 46, v = 51 }

-- ---- surfaces ----
local function panel(base, edge, stripe)
  return fn(function(x, y)
    if x == 0 or y == 0 then return edge end
    if x == 15 or y == 15 then return 32 end
    if y == 7 or y == 8 then return stripe end
    return hash(x, y, 1) < 0.08 and edge or base
  end)
end

local brick = fn(function(x, y)
  local row = y // 4
  if y % 4 == 3 then return 33 end
  if (x + (row % 2) * 4) % 8 == 7 then return 33 end
  return hash(x // 8, row, 2) < 0.5 and 53 or 54
end)

local metal = fn(function(x, y)
  if (x == 2 or x == 13) and (y == 2 or y == 13) then return 38 end
  if x == 0 or y == 0 then return 37 end
  return 35 + math.floor(hash(x, y, 3) * 2)
end)

local function door(stripe)
  return fn(function(x, y)
    if x == 7 or x == 8 then return 33 end
    if y >= 13 then return ((x + y) // 2) % 2 == 0 and 10 or 32 end
    if y >= 5 and y <= 6 then return stripe end
    return x % 7 == 0 and 37 or 36
  end)
end

local exit = fn(function(x, y)
  if x >= 4 and x <= 11 and y >= 4 and y <= 11 then
    if x == 4 or x == 11 or y == 4 or y == 11 then return 39 end
    return (y >= 6 and y <= 9 and x >= 6 and x <= 9) and 11 or 46
  end
  return x == 0 and 37 or 35
end)

local crate = fn(function(x, y)
  if x == 0 or y == 0 or x == 15 or y == 15 then return 41 end
  if x == y or x == 15 - y then return 41 end
  return 55
end)

local floor = fn(function(x, y)
  if x % 8 == 0 or y % 8 == 0 then return 35 end
  return hash(x, y, 4) < 0.1 and 38 or 37
end)

local grate = fn(function(x, y) return (x % 3 == 0 or y % 3 == 0) and 34 or 32 end)

local ceiling = fn(function(x, y) return (x == 0 or y == 0) and 34 or 35 end)

local light = fn(function(x, y)
  if x >= 3 and x <= 12 and y >= 5 and y <= 10 then return (y == 5 or y == 10) and 51 or 7 end
  return 34
end)

local neon = fn(function(x, y)
  if (y == 4 or y == 11) and x > 1 and x < 14 then return 14 end
  if (x == 4 or x == 11) and y > 3 and y < 12 then return 63 end
  return x == 0 and 61 or 60
end)

local screen = fn(function(x, y)
  if x < 2 or x > 13 or y < 2 or y > 13 then return 35 end
  return (y % 3 == 0 and hash(x, y, 5) < 0.6) and 51 or 48
end)

local pipes = fn(function(x, y)
  local p = x % 5
  if p == 0 then return 33 end
  return p == 2 and 38 or 36
end)

-- ---- enemies: a syndicate grunt and a security drone ----
local grunt1 = text({
  "......dddd......",
  ".....dggggd.....",
  ".....drrrrd.....",
  ".....dSssSd.....",
  "......dssd......",
  "....ddGGGGdd....",
  "...dGGgGGgGGd...",
  "...dGgdGGdgGd...",
  "...ds.dGGd.sdkk.",
  "...ss.dGGd.skkk.",
  ".....dDDDDd.....",
  ".....dD..Dd.....",
  ".....dD..Dd.....",
  ".....dD...Dd....",
  "....kkk...kkk...",
  "....kkk...kkk...",
}, K)

local grunt2 = text({
  "......dddd......",
  ".....dggggd.....",
  ".....drrrrd.....",
  ".....dSssSd.....",
  "......dssd......",
  "....ddGGGGdd....",
  "...dGGgGGgGGd...",
  "...dGgdGGdgGd...",
  "...ds.dGGd.sdkk.",
  "...ss.dGGd.skkk.",
  ".....dDDDDd.....",
  ".....dD..Dd.....",
  "....dD...Dd.....",
  "....dD....Dd....",
  "...kkk....kkk...",
  "...kkk.....kk...",
}, K)

local grunt_shoot = text({
  "......dddd......",
  ".....dggggd.....",
  ".....drrrrd.....",
  ".....dSssSd.....",
  "......dssd......",
  "....ddGGGGdd....",
  "...dGGgGGgGGd...",
  "...dGgdGGdgGd...",
  "....dsdkkkkd....",
  ".....ssk.yyoy...",
  ".....dDDDyoyo...",
  ".....dD..Dyy....",
  ".....dD..Dd.....",
  ".....dD..Dd.....",
  "....kkk..kkk....",
  "....kkk..kkk....",
}, K)

local grunt_dead = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "..........m.....",
  ".....ddd.mMm....",
  "..ddggGGGGdrm...",
  ".dDDdGgGGGdrrm..",
  "kkDDdGGGGGdSsm..",
  ".mmmMMmmmMMMmmm.",
  "..mmmMmmmmMmm...",
}, K)

local grunt_down = text({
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
  ".....ddd...dd...",
  "..ddggGGGGdggd..",
  ".dDDdGgGGGdrrd..",
  "kkDDdGGGGGdSsd..",
  "..dddddddddddd..",
  "................",
}, K)

local drone = text({
  "................",
  "..ll........ll..",
  "..dddd....dddd..",
  "....dd....dd....",
  ".....dggggd.....",
  "....dgGGGGgd....",
  "...dgGwwwwGgd...",
  "...dgwbbbbwgd...",
  "...dgwbcCbwgd...",
  "...dgwbbbbwgd...",
  "...dgGwwwwGgd...",
  "....dgGGGGgd....",
  ".....dgddgd.....",
  "......d..d......",
  "................",
  "................",
}, K)

local drone_fire = text({
  "................",
  "..ll........ll..",
  "..dddd....dddd..",
  "....dd....dd....",
  ".....dggggd.....",
  "....dgGGGGgd....",
  "...dgGwwwwGgd...",
  "...dgwrrrrwgd...",
  "...dgwrPPrwgd...",
  "...dgwrrrrwgd...",
  "...dgGwwwwGgd...",
  "....dgGGGGgd....",
  ".....dgccgd.....",
  "......cccc......",
  ".......cc.......",
  "................",
}, K)

local drone_wreck = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "......l.........",
  "...l..dd...o....",
  "....dgggd.oy....",
  "...dgGwbgd......",
  "..dgGwbbwgd..l..",
  ".DDDDDDDDDDDDD..",
  "................",
}, K)

-- ---- pickups ----
local medkit = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "....wwwwwwww....",
  "...wWWWWWWWWw...",
  "...wWWWrrWWWw...",
  "...wWWWrrWWWw...",
  "...wWrrrrrrWw...",
  "...wWrrrrrrWw...",
  "...wWWWrrWWWw...",
  "...wWWWrrWWWw...",
  "...wWWWWWWWWw...",
  "....gggggggg....",
  "................",
}, K)

local bullets = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  ".....Y.Y.Y......",
  "....YyYyYyY.....",
  "....YyYyYyY.....",
  "...aaaaaaaaaa...",
  "...aAAAAAAAAa...",
  "...aAyyyyyyAa...",
  "...aAAAAAAAAa...",
  "...aaaaaaaaaa...",
  "................",
}, K)

local shells = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "....rr.rr.rr....",
  "....rr.rr.rr....",
  "....Rr.Rr.Rr....",
  "....Rr.Rr.Rr....",
  "....Rr.Rr.Rr....",
  "....YY.YY.YY....",
  "....YY.YY.YY....",
  "................",
}, K)

local cell = text({
  "................",
  "................",
  "................",
  "................",
  "......gggg......",
  ".....gwwwwg.....",
  ".....gcvvcg.....",
  ".....gcCCcg.....",
  ".....gcvvcg.....",
  ".....gcCCcg.....",
  ".....gcvvcg.....",
  ".....gcCCcg.....",
  ".....gwwwwg.....",
  "......gggg......",
  "................",
  "................",
}, K)

local function keycard(c1, c2)
  return text({
    "................",
    "................",
    "................",
    "................",
    "................",
    "................",
    "....wwwwwwww....",
    "....w" .. c1 .. c1 .. c1 .. c1 .. c1 .. c1 .. "w....",
    "....w" .. c1 .. "kk" .. c1 .. c1 .. c1 .. "w....",
    "....w" .. c2 .. c2 .. c2 .. c2 .. c2 .. c2 .. "w....",
    "....wYYYYYYw....",
    "....wwwwwwww....",
    "................",
    "................",
    "................",
    "................",
  }, K)
end

local shotgun_item = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "..ddddddddddd...",
  "..dlllllllllldd.",
  "..ddddddaaaAAAA.",
  ".........aAAAAa.",
  "..........aa....",
  "................",
  "................",
  "................",
  "................",
}, K)

local plasma_item = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "...cc...........",
  "..pppppppppppp..",
  ".ppcvcvcvpPPPpp.",
  "..pppppppppppp..",
  "........pp.pp...",
  "........pp......",
  "................",
  "................",
  "................",
  "................",
}, K)

-- ---- effects ----
local blood = text({
  "................",
  "................",
  "......m.........",
  "...m..mm..m.....",
  "....mMMMm.......",
  "..mMMrrMMm..m...",
  "...MrrrrrMm.....",
  "..mMrrRrrMMm....",
  "...MMrrrrMM.....",
  "....mMMMMm..m...",
  "..m...mm........",
  "......m....m....",
  "................",
  "................",
  "................",
  "................",
}, K)

local gibs = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "....m......m....",
  "...mMm....MrM...",
  "....m.Mm...m....",
  "......MrM.......",
  "..m....m...mM...",
  ".mMm......MrrM..",
  "..m........MM...",
  "................",
  "................",
}, K)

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

local plasma_ball = text({
  "................",
  "................",
  "................",
  "................",
  "......cccc......",
  ".....cvvvvc.....",
  "....cvWWWWvc....",
  "....cvWWWWvc....",
  "....cvWWWWvc....",
  "....cvWWWWvc....",
  ".....cvvvvc.....",
  "......cccc......",
  "................",
  "................",
  "................",
  "................",
}, K)

local function boom(r1, r2)
  return fn(function(x, y)
    local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, r1) * 2.5
    if d < r1 then return 7 end
    if d < r1 + 2 then return 10 end
    if d < r2 then return 9 end
    if d < r2 + 1.5 then return 25 end
    return -1
  end)
end

local enemy_bullet = text({
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
  "......oooo......",
  ".....oyyyyo.....",
  ".....oyWWyo.....",
  "......oooo......",
  "................",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)

local barrel = text({
  "................",
  "................",
  "................",
  ".....dddddd.....",
  "....dEEEEEEd....",
  "....dEeEEEEd....",
  "....dddddddd....",
  "....dEEyyEEd....",
  "....dEykkyEd....",
  "....dEEyyEEd....",
  "....dddddddd....",
  "....dEeEEEEd....",
  "....dEEEEEEd....",
  ".....dddddd.....",
  "................",
  "................",
}, K)

-- ---- first-person weapons (32x32, seen from behind) ----
local pistol = text({
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "..............dddd..............",
  ".............dlllld.............",
  ".............dlwwld.............",
  ".............dlggld.............",
  ".............dlggld.............",
  ".............dlggld.............",
  "............ddlggldd............",
  "...........dGGGGGGGGd...........",
  "...........dGgggggggd...........",
  "...........dGgDDDDggd...........",
  "...........dGgDDDDggd...........",
  "...........sssDDDDsss...........",
  "..........sstsDDDDstss..........",
  ".........sstttsDDsttts..........",
  ".........stttttsstttts..........",
  "........sstttttttttttss.........",
  "........stttttttttttttts........",
  ".......sstttttttttttttss........",
  ".......stttttttttttttttts.......",
  "......ssttttttttttttttttss......",
  "......stttttttttttttttttts......",
  "......stttttttttttttttttts......",
}, K, 2)

local shotgun = text({
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "..............dddd..............",
  ".............dlwld..............",
  ".............dlgldd.............",
  ".............dlglld.............",
  ".............dlgggd.............",
  ".............dlgggd.............",
  ".............dlgggd.............",
  "............ddlgggdd............",
  "............dlggggggd...........",
  "............dGGGGGGGd...........",
  "............aAAAAAAAa...........",
  "...........aAAaaaaAAAa..........",
  "...........aAAaaaaAAAa..........",
  "...........aAAAAAAAAAa..........",
  "..........saAAAAAAAAAas.........",
  ".........sstaAAAAAAAAtss........",
  ".........stttaAAAAAAattts.......",
  "........sstttaaaaaaaattss.......",
  "........stttttttttttttttss......",
  ".......sstttttttttttttttts......",
  ".......stttttttttttttttttts.....",
  "......sstttttttttttttttttts.....",
  "......stttttttttttttttttttts....",
  ".....sstttttttttttttttttttss....",
  ".....sttttttttttttttttttttts....",
  ".....sttttttttttttttttttttts....",
}, K, 2)

local plasma = text({
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "...............cc...............",
  "..............cvvc..............",
  ".............ppccpp.............",
  ".............pPccPp.............",
  "............ppPccPpp............",
  "............pPPccPPp............",
  "...........ppPPccPPpp...........",
  "...........pPPCccCPPp...........",
  "...........pPPcvvcPPp...........",
  "..........ppPPcvvcPPpp..........",
  "..........pppppppppppp..........",
  "..........pDDDDDDDDDDp..........",
  "..........pDccccccccDp..........",
  ".........spDDDDDDDDDDps.........",
  "........sstpppppppppptss........",
  "........sttttttttttttttts.......",
  ".......ssttttttttttttttss.......",
  ".......stttttttttttttttts.......",
  "......sstttttttttttttttts.......",
  "......stttttttttttttttttts......",
  ".....sstttttttttttttttttss......",
  ".....stttttttttttttttttttts.....",
  ".....stttttttttttttttttttts.....",
  "....sstttttttttttttttttttss.....",
  "....stttttttttttttttttttttts....",
}, K, 2)

local flash = fn(function(x, y)
  local d = math.sqrt((x - 15.5) ^ 2 + (y - 15.5) ^ 2) + hash(x, y, 9) * 4
  if d < 4 then return 7 end
  if d < 7 then return 10 end
  if d < 10 then return 9 end
  return -1
end, 2)

-- ---- the Warden: a security mech ----
local warden = text({
  "................................",
  "..........dddddddddddd..........",
  ".........dggggggggggggd.........",
  "........dgGGGGGGGGGGGGgd........",
  "........dgGrrrrrrrrrrGgd........",
  "........dgGrRRRRRRRRrGgd........",
  "........dgGrrrrrrrrrrGgd........",
  "........dgGGGGGGGGGGGGgd........",
  "....dddddggggggggggggggddddd....",
  "...dgggdGGGGGGGGGGGGGGGGdgggd...",
  "..dgGGgdGgggggggggggggGGdgGGgd..",
  "..dgGGgdGgDDDDDDDDDDDDgGdgGGgd..",
  "..dgGGgdGgDppppppppppDgGdgGGgd..",
  "..dgGGgdGgDpPPPPPPPPpDgGdgGGgd..",
  "..dllllDGgDppppppppppDgGDllllD..",
  "..dkkkkdGgDDDDDDDDDDDDgGdkkkkd..",
  "..dkookdGggggggggggggggGdkookd..",
  "..dkkkkdGGGGGGGGGGGGGGGGdkkkkd..",
  "...dddd.dddddddddddddddd.dddd...",
  ".........dGGgd....dgGGd.........",
  ".........dGGgd....dgGGd.........",
  "........dgGGgd....dgGGgd........",
  "........dgGGgd....dgGGgd........",
  "........dgGGgd....dgGGgd........",
  "........dgllgd....dgllgd........",
  "........dgGGgd....dgGGgd........",
  ".......dgGGGgd....dgGGGgd.......",
  ".......dgGGGgd....dgGGGgd.......",
  "......ddgGGGgdd..ddgGGGgdd......",
  "......dDDDDDDDd..dDDDDDDDd......",
  ".....dDDDDDDDDd..dDDDDDDDDd.....",
  ".....kkkkkkkkkk..kkkkkkkkkk.....",
}, K, 2)

local warden_fire = text({
  "................................",
  "..........dddddddddddd..........",
  ".........dggggggggggggd.........",
  "........dgGGGGGGGGGGGGgd........",
  "........dgGyyyyyyyyyyGgd........",
  "........dgGyWWWWWWWWyGgd........",
  "........dgGyyyyyyyyyyGgd........",
  "........dgGGGGGGGGGGGGgd........",
  "....dddddggggggggggggggddddd....",
  "...dgggdGGGGGGGGGGGGGGGGdgggd...",
  "..dgGGgdGgggggggggggggGGdgGGgd..",
  "..dgGGgdGgDDDDDDDDDDDDgGdgGGgd..",
  "..dgGGgdGgDppppppppppDgGdgGGgd..",
  "..dgGGgdGgDpPPPPPPPPpDgGdgGGgd..",
  "..dllllDGgDppppppppppDgGDllllD..",
  "..dkkkkdGgDDDDDDDDDDDDgGdkkkkd..",
  ".cdkyykdGggggggggggggggGdkyykdc.",
  "cvdkyykdGGGGGGGGGGGGGGGGdkyykdvc",
  "cvcdddd.dddddddddddddddd.ddddcvc",
  ".cc......dGGgd....dgGGd......cc.",
  ".........dGGgd....dgGGd.........",
  "........dgGGgd....dgGGgd........",
  "........dgGGgd....dgGGgd........",
  "........dgGGgd....dgGGgd........",
  "........dgllgd....dgllgd........",
  "........dgGGgd....dgGGgd........",
  ".......dgGGGgd....dgGGGgd.......",
  ".......dgGGGgd....dgGGGgd.......",
  "......ddgGGGgdd..ddgGGGgdd......",
  "......dDDDDDDDd..dDDDDDDDd......",
  ".....dDDDDDDDDd..dDDDDDDDDd.....",
  ".....kkkkkkkkkk..kkkkkkkkkk.....",
}, K, 2)

local warden_dead = fn(function(x, y)
  if y < 18 then return -1 end
  local h = hash(x, y, 7)
  if y == 31 then return 32 end
  if h < 0.15 then return 9 end
  if h < 0.5 then return 36 end
  if h < 0.7 then return 34 end
  return x % 5 == 0 and 38 or -1
end, 2)

return {
  cart = "neon_siege",
  rows = 9,
  sprites = {
    [0] = panel(35, 37, 62), [1] = brick, [2] = metal, [3] = door(36), [4] = door(8), [5] = door(12), [6] = exit,
    [7] = crate, [8] = floor, [9] = grate, [10] = ceiling, [11] = light, [12] = neon, [13] = screen, [14] = pipes,
    [16] = grunt1, [17] = grunt2, [18] = grunt_shoot, [19] = grunt_dead, [20] = drone, [21] = drone_fire,
    [22] = drone_wreck, [23] = grunt_down,
    [24] = medkit, [25] = bullets, [26] = shells, [27] = cell, [28] = keycard("r", "R"), [29] = keycard("b", "n"),
    [30] = shotgun_item, [31] = plasma_item,
    [32] = blood, [33] = gibs, [34] = spark, [35] = plasma_ball, [36] = boom(2, 5), [37] = boom(4, 7),
    [38] = enemy_bullet, [39] = barrel,
    [40] = pistol, [42] = shotgun, [44] = plasma, [46] = flash,
    [56] = warden, [58] = warden_fire, [60] = warden_dead,
  },
}
