-- Pixel art for Bastion Path (CC BY 4.0).
-- 0-7 land (grass x2, road, tree, rock, water, gate, keep); 8-11 towers (arrow, cannon, frost,
-- lightning); 12 lock, 13 coin, 14 heart, 15 cursor; 16-21 raiders (raider, runner, ironclad, bat,
-- mender, warlord); 22 faster, 23 next wave; 24-29 the raiders as white hit flashes; 30 bridge.
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, n = 1, W = 7, w = 39, g = 37, G = 35, d = 33, r = 8, R = 53, o = 9, y = 10, Y = 58,
            l = 11, L = 46, f = 45, b = 12, B = 49, c = 51, C = 63, p = 14, P = 61, s = 15, S = 43, t = 42, T = 41,
            e = 40, m = 13, M = 29, i = 27, I = 3 }

local grass = fn(function(x, y)
  local h = hash(x, y, 1)
  if h < 0.12 then return 47 elseif h < 0.3 then return 45 end
  return 46
end)
local flowers = fn(function(x, y)
  if (x == 4 and y == 5) or (x == 11 and y == 10) or (x == 7 and y == 13) then return 10 end
  if (x == 3 and y == 5) or (x == 5 and y == 5) or (x == 4 and (y == 4 or y == 6)) then return 7 end
  return grass.at(x, y)
end)
local road = fn(function(x, y)
  local h = hash(x, y, 2)
  if h < 0.1 then return 41 elseif h < 0.25 then return 43 end
  return 42
end)
local water = fn(function(x, y)
  if (y % 6 == 2 and x % 8 < 4) or (y % 6 == 5 and (x + 4) % 8 < 3) then return 51 end
  return hash(x, y, 3) < 0.3 and 49 or 50
end)
local bridge = fn(function(x, y)
  if y == 0 or y == 15 then return 40 end
  if x % 5 == 4 then return 40 end
  return (y == 1 or y == 14) and 55 or 41
end)

local tree = text({
  "......LLLL......",
  "....LLlLLLLL....",
  "...LlllLLLLLL...",
  "..LllLLLLLfLLL..",
  "..LlLLLLLLLLfL..",
  ".LLLLLLLLLLLfLL.",
  ".LlLLLLLLLfLLLL.",
  ".LLLLLLLLLLLfLf.",
  "..LLLLLfLLLLfL..",
  "..fLLLLLLLLffL..",
  "...ffLLLfffff...",
  ".....ffTeff.....",
  "......eTe.......",
  "......eTe.......",
  ".....eeTee......",
  "................",
}, K)
local rock = text({
  "................",
  "................",
  "................",
  "................",
  "......gggg......",
  "....ggwwggg.....",
  "...gwwgggggG....",
  "...gwgggggGGG...",
  "..gggggggGGGGG..",
  "..ggggggGGGGGG..",
  "..GggggGGGGGGd..",
  "...GGGGGGGGGd...",
  "....ddddddd.....",
  "................",
  "................",
  "................",
}, K)
local gate = text({
  "GGGGGGGGGGGGGGGG",
  "GggggggggggggggG",
  "GgdddddddddddggG",
  "GgdkkkkkkkkkdggG",
  "GgdkkkkkkkkkkdgG",
  "GdkkkkPkkkkkkkdG",
  "GdkkkPpPkkkkkkdG",
  "GdkkkkPkkkkPkkdG",
  "GdkkkkkkkkkpPkdG",
  "GdkkkkkkkkkkkkdG",
  "GdkkkkkkkkkkkkdG",
  "GdkkkkkkkkkkkkdG",
  "GdkkkkkkkkkkkkdG",
  "GdkkkkkkkkkkkkdG",
  "GdttttttttttttdG",
  "GGGGGGGGGGGGGGGG",
}, K)
local keep = text({
  ".bb.....b.......",
  ".bBb....bb......",
  ".b......b.......",
  ".T..g.g.T.g.g...",
  ".T..ggggTgggg...",
  "ggg.ggwgggwgg.gg",
  "gwgggggggggggggg",
  "ggggwgg.Gggggwgg",
  "gggggg.kkGgggggg",
  "ggwggg.kkGggwggg",
  "gggggg.kkGgggggg",
  "Gggggg.kkGgggggG",
  "GGgggg.kkGggggGG",
  "GGGGGG.kkGGGGGGG",
  "dddddd.kkdddddd.",
  "................",
}, K)

-- ---- towers: stone bases, each with its own top ----
local arrow_t = text({
  "................",
  ".......o........",
  "......TTT.......",
  ".....TtttT......",
  "....TttttT......",
  "...TTTTTTTTT....",
  "....eTTTTTe.....",
  "....eTkkkTe.....",
  "....eTTTTTe.....",
  "....eTTkTTe.....",
  "...gggggggggg...",
  "...gwggggwggG...",
  "...ggggGgggGG...",
  "...gGggggGGGG...",
  "...dddddddddd...",
  "................",
}, K)
local cannon_t = text({
  "................",
  "................",
  "........kkkk....",
  ".......kGGGdk...",
  "......kGGGdk....",
  ".....kGGGdk.....",
  "....dkGGdk......",
  "...gdddddd......",
  "..gggggggggg....",
  "..gwgg.gg.ggG...",
  "..gggggggggGG...",
  "..gwgggggwgGG...",
  "..ggggGgggGGG...",
  "..gGgggGGGGGG...",
  "..dddddddddd....",
  "................",
}, K)
local frost_t = text({
  "........W.......",
  ".......cWc......",
  "......cCWCc.....",
  "......cCcCc.....",
  ".....bcCcCcb....",
  "......bcCcb.....",
  ".......bcb......",
  "......BBBBB.....",
  ".....BbbbbbB....",
  "...gggggggggg...",
  "...gwggggwggG...",
  "...ggggGgggGG...",
  "...gGggggGGGG...",
  "...ggggggGGGG...",
  "...dddddddddd...",
  "................",
}, K)
local bolt_t = text({
  ".......yW.......",
  "......yWy.......",
  ".......YTT......",
  "......TooT......",
  "......TttT......",
  "......TooT......",
  "......TttT......",
  "......TooT......",
  ".....TTTTTT.....",
  "...gggggggggg...",
  "...gwggggwggG...",
  "...ggggGgggGG...",
  "...gGggggGGGG...",
  "...ggggggGGGG...",
  "...dddddddddd...",
  "................",
}, K)

local lock = text({
  "................",
  "................",
  "......gggg......",
  ".....g....g.....",
  ".....g....g.....",
  ".....g....g.....",
  "....YYYYYYYY....",
  "....YyyyyyyY....",
  "....YyyTTyyY....",
  "....YyyTTyyY....",
  "....YyyyTyyY....",
  "....YyyyyyyY....",
  "....YYYYYYYY....",
  "................",
  "................",
  "................",
}, K)
local coin = text({
  "................",
  "................",
  ".....YYYYY......",
  "....YyyyyyY.....",
  "...YyyWyyyyY....",
  "...YyWyYYyyY....",
  "...YyyyYyyyY....",
  "...YyyyYyyyY....",
  "...YyyyYyyyY....",
  "...YyyYYYyyY....",
  "....YyyyyyY.....",
  ".....YYYYY......",
  "................",
  "................",
  "................",
  "................",
}, K)
local heart = text({
  "................",
  "................",
  "...RRR...RRR....",
  "..RrrrR.RrrrR...",
  "..RrWrrRrrrrR...",
  "..RrrrrrrrrrR...",
  "..RrrrrrrrrrR...",
  "...RrrrrrrrR....",
  "....RrrrrrR.....",
  ".....RrrrR......",
  "......RrR.......",
  ".......R........",
  "................",
  "................",
  "................",
  "................",
}, K)
local cursor = fn(function(x, y)
  local edge = x == 0 or x == 15 or y == 0 or y == 15
  local corner = (x < 5 or x > 10) and (y < 5 or y > 10)
  if edge and corner then return 7 end
  if (x == 1 or x == 14 or y == 1 or y == 14) and corner then return 0 end
  return -1
end)

-- ---- raiders ----
local raider = text({
  "................",
  "................",
  "......RRRR......",
  ".....RrrrrR.....",
  ".....RssssR.....",
  ".....RskskR.....",
  "......ssss......",
  ".....TTTTTT.....",
  "....sTttttTs....",
  "....sTttttTs....",
  "......TttT......",
  "......TTTT......",
  "......T..T......",
  ".....kk..kk.....",
  "................",
  "................",
}, K)
local runner = text({
  "................",
  "................",
  "................",
  ".......PPPP.....",
  "......PssskP....",
  "......Psssss....",
  ".......pppp.....",
  "....ppppppp.....",
  "...s.pPPPp.s....",
  "......pppp......",
  ".....pp..pp.....",
  "....pp....pp....",
  "...kk......kk...",
  "................",
  "................",
  "................",
}, K)
local ironclad = text({
  "................",
  "......gggg......",
  ".....gwwwwg.....",
  ".....gkdkdg.....",
  ".....gggggg.....",
  "...gggwwwwggg...",
  "..gwgggggggggg..",
  "..gggGGGGGGgGg..",
  "..sgggggggggGs..",
  "...ggGGGGGGgg...",
  "....gg....gg....",
  "....GG....GG....",
  "...kkk....kkk...",
  "................",
  "................",
  "................",
}, K)
local bat = text({
  "................",
  "................",
  "................",
  ".M............M.",
  ".MM...M..M...MM.",
  ".MmM..MMMM..MmM.",
  ".MmmMMMMMMMMmmM.",
  ".MmmmMrMMrMmmmM.",
  "..MmmMMMMMMmmM..",
  "...MM.MMMM.MM...",
  "......M..M......",
  "................",
  "................",
  "................",
  "................",
  "................",
}, K)
local mender = text({
  "................",
  ".......ii.......",
  "......iIIi......",
  "......IssI......",
  "......IskI......",
  ".....iiiiii.....",
  "....iiWWiiii....",
  "....iWWWWiiis...",
  "....iiWWiiiit...",
  "....iiiiiiiit...",
  ".....iiiiii.t...",
  ".....ii..ii.t...",
  ".....IIk.IIkt...",
  "................",
  "................",
  "................",
}, K)
local warlord = text({
  "...y........y...",
  "...yy.RRRR.yy...",
  "....yRRRRRRy....",
  ".....RskskR.....",
  ".....RssssR.....",
  "...RRRRRRRRRR...",
  "..RRrrrrrrrrRR..",
  "..sRrrryyrrrRs..",
  "..sRrrrrrrrrRs..",
  "..gRRRRRRRRRRg..",
  "...RRrrrrrrRR...",
  "....RR....RR....",
  "....RR....RR....",
  "...kkk....kkk...",
  "................",
  "................",
}, K)
local function flash(s)
  return fn(function(x, y) return s.at(x, y) >= 0 and 7 or -1 end)
end

local faster = text({
  "................",
  "................",
  "................",
  "...W....W.......",
  "...WW...WW......",
  "...WWW..WWW.....",
  "...WWWW.WWWW....",
  "...WWWWWWWWWW...",
  "...WWWW.WWWW....",
  "...WWW..WWW.....",
  "...WW...WW......",
  "...W....W.......",
  "................",
  "................",
  "................",
  "................",
}, K)
local play = text({
  "................",
  "................",
  "................",
  ".....W..........",
  ".....WW.........",
  ".....WWW........",
  ".....WWWW.......",
  ".....WWWWW......",
  ".....WWWW.......",
  ".....WWW........",
  ".....WW.........",
  ".....W..........",
  "................",
  "................",
  "................",
  "................",
}, K)

return {
  cart = "bastion_path",
  rows = 4,
  sprites = {
    [0] = grass, [1] = flowers, [2] = road, [3] = tree, [4] = rock, [5] = water, [6] = gate, [7] = keep,
    [8] = arrow_t, [9] = cannon_t, [10] = frost_t, [11] = bolt_t, [12] = lock, [13] = coin, [14] = heart, [15] = cursor,
    [16] = raider, [17] = runner, [18] = ironclad, [19] = bat, [20] = mender, [21] = warlord, [22] = faster, [23] = play,
    [24] = flash(raider), [25] = flash(runner), [26] = flash(ironclad), [27] = flash(bat), [28] = flash(mender),
    [29] = flash(warlord), [30] = bridge,
  },
}
