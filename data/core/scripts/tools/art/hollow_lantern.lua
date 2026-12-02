-- Pixel art for Hollow Lantern (CC BY 4.0). Pictures are painted on small canvases with shapes and
-- text stamps, then cut into 16x16 cells. Layout (cell numbers):
--  0-10 tiles (plaster, plank, stone, grass, cobble, water, rock, sand, cave, brick, jetty), 11 cursor,
--  12 cursor over a hotspot, 13 soil, 14 window, 15 shelf with the lamp, 16-32 items, 33 crate, 34 sack,
--  35 barrel, 36 valve, 37 iron ring, 38 gull nest, 39 net, 40/48 Tamsin, 41/49 Tamsin walking,
--  42/50 Maud, 43/51 Fen, 44/52 Ivo, 45/53 door, 46/54 stove, 47/55 sail post, 56-57 bed with Odran,
--  58-59 desk, 60-62 boat, 63 well, 64 tank (2x2), 66 shed (2x2), 68 dark lantern (2x2),
--  70 lit lantern (2x2), 80 empty shelf, 81 gull, 82 signpost, 83 hanging rope, 84 notice board,
--  85 workshop sign, 86 Odran's face, 87 sparkle.
local lib = require("tools.art.lib")
local fn = lib.fn

-- a canvas wc x hc cells big; px[y * w + x] = colour
local function new(wc, hc) return { w = wc * 16, h = hc * 16, wc = wc, hc = hc, px = {} } end
local function P(c, x, y, col)
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  if x >= 0 and y >= 0 and x < c.w and y < c.h then c.px[y * c.w + x] = col end
end
local function R(c, x, y, w, h, col) for yy = y, y + h - 1 do for xx = x, x + w - 1 do P(c, xx, yy, col) end end end
local function D(c, cx, cy, r, col)
  for yy = math.floor(cy - r), math.ceil(cy + r) do
    for xx = math.floor(cx - r), math.ceil(cx + r) do
      if (xx - cx) ^ 2 + (yy - cy) ^ 2 <= r * r + r * 0.6 then P(c, xx, yy, col) end
    end
  end
end
local function L(c, x0, y0, x1, y1, col)
  local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
  for i = 0, n do P(c, x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, col) end
end
-- text stamp: one letter per pixel, "." (or a letter missing from the key) stays as it is
local function T(c, x, y, rows, key)
  for j, r in ipairs(rows) do
    for i = 1, #r do
      local col = key[r:sub(i, i)]
      if col then P(c, x + i - 1, y + j - 1, col) end
    end
  end
end
-- a dark line around everything painted so far
local function outline(c, col)
  local add = {}
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      if not c.px[y * c.w + x] then
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nx, ny = x + d[1], y + d[2]
          if nx >= 0 and ny >= 0 and nx < c.w and ny < c.h and c.px[ny * c.w + nx] then add[#add + 1] = y * c.w + x; break end
        end
      end
    end
  end
  for _, i in ipairs(add) do c.px[i] = col end
end

local S = {}
local function place(c, first)
  for r = 0, c.hc - 1 do
    for q = 0, c.wc - 1 do
      S[first + r * 8 + q] = fn(function(x, y) return c.px[(r * 16 + y) * c.w + q * 16 + x] or -1 end)
    end
  end
end
local H = lib.hash

-- ---------------------------------------------------------------- tiles
S[0] = fn(function(x, y) -- whitewashed plaster, a little stained
  local h = H(x, y, 1)
  if h < 0.05 then return 22 end
  return H(x // 4, y // 4, 2) < 0.25 and 22 or (h < 0.5 and 6 or 39)
end)
S[1] = fn(function(x, y) -- floor planks
  if y % 4 == 0 then return 40 end
  if (x + (y // 4) * 5) % 16 == 0 then return 40 end
  return H(x, y, 3) < 0.2 and 41 or 42
end)
S[2] = fn(function(x, y) -- stone blocks
  local row = y // 8
  if y % 8 == 0 or (x + row * 8) % 16 == 0 then return 34 end
  return H(x // 2, y // 2, 4 + row) < 0.3 and 36 or (H(x, y, 5) < 0.15 and 38 or 37)
end)
S[3] = fn(function(x, y) -- grass
  local h = H(x, y, 6)
  if h < 0.15 then return 47 elseif h < 0.55 then return 46 end
  return 45
end)
S[4] = fn(function(x, y) -- cobbles
  local cx, cy = (x + (y // 6 % 2) * 4) % 8, y % 6
  if cx == 0 or cy == 0 then return 34 end
  return H(x // 8, y // 6, 7) < 0.5 and 36 or 37
end)
S[5] = fn(function(x, y) -- dark sea water
  if (y % 6 == 1 and (x + y) % 8 < 3) then return 50 end
  return H(x, y, 8) < 0.2 and 49 or 48
end)
S[6] = fn(function(x, y) -- cliff rock
  local h = H(x // 3, y // 3, 9)
  if (x + y * 2) % 11 == 0 then return 33 end
  return h < 0.3 and 34 or (h < 0.75 and 35 or 36)
end)
S[7] = fn(function(x, y) return H(x, y, 10) < 0.25 and 22 or 43 end) -- wet sand
S[8] = fn(function(x, y) -- cave wall
  local h = H(x // 2, y // 2, 11)
  return h < 0.2 and 60 or (h < 0.7 and 17 or 33)
end)
S[9] = fn(function(x, y) -- lighthouse brick
  local row = y // 4
  if y % 4 == 3 or (x + row * 4) % 8 == 7 then return 21 end
  return H(x // 8, row, 12) < 0.3 and 20 or 41
end)
S[10] = fn(function(x, y) -- jetty planks seen from the side
  if y < 2 then return 42 end
  if y == 2 or x % 8 == 0 then return 40 end
  return y < 6 and 41 or (H(x, y, 13) < 0.4 and 40 or 55)
end)
S[13] = fn(function(x, y) -- garden soil
  if y < 2 then return H(x, 0, 14) < 0.5 and 46 or -1 end
  return H(x, y, 15) < 0.25 and 16 or (y % 5 == 0 and 40 or 4)
end)

-- cursors
do
  local c = new(1, 1)
  T(c, 0, 0, {
    "k.........", "kwk.......", "kwwk......", "kwwwk.....", "kwwwwk....", "kwwwwwk...", "kwwwwwwk..",
    "kwwwwwwwk.", "kwwwwkkkk.", "kwwkwk....", "kwk.kwk...", "kk..kwk...", "k....kk...",
  }, { k = 0, w = 7 })
  place(c, 11)
  local h = new(1, 1)
  T(h, 0, 0, {
    "k.........", "kyk.......", "kyyk......", "kyyyk.....", "kyyyyk....", "kyyyyyk...", "kyyyyyyk..",
    "kyyyyyyyk.", "kyyyykkkk.", "kyykyk....", "kyk.kyk...", "kk..kyk...", "k....kk...",
  }, { k = 0, y = 10 })
  place(h, 12)
end

-- window with fog behind
do
  local c = new(1, 1)
  R(c, 1, 1, 14, 14, 41)
  R(c, 2, 2, 12, 12, 38)
  for y = 2, 13 do for x = 2, 13 do if H(x, y // 2, 16) < 0.3 then P(c, x, y, 39) end end end
  R(c, 7, 2, 2, 12, 41)
  R(c, 2, 7, 12, 2, 41)
  R(c, 0, 14, 16, 2, 42)
  place(c, 14)
end

-- shelf (with and without the hand lamp)
local function shelf(with_lamp, cell)
  local c = new(1, 1)
  R(c, 0, 12, 16, 3, 42)
  R(c, 0, 15, 16, 1, 40)
  P(c, 2, 15, 40); R(c, 2, 15, 2, 1, 40)
  R(c, 10, 6, 4, 6, 53); R(c, 10, 6, 4, 1, 54) -- a book
  if with_lamp then
    R(c, 3, 9, 6, 3, 36); R(c, 4, 5, 4, 4, 38); R(c, 4, 3, 4, 2, 36); L(c, 3, 3, 3, 6, 36); L(c, 8, 3, 8, 6, 36)
    P(c, 5, 6, 39)
  end
  place(c, cell)
end
shelf(true, 15)
shelf(false, 80)

-- ---------------------------------------------------------------- items
local function item(cell, paint)
  local c = new(1, 1)
  paint(c)
  for i, v in pairs(c.px) do if v == -1 then c.px[i] = nil end end
  outline(c, 0)
  place(c, cell)
end
item(16, function(c) -- key
  D(c, 4.5, 4.5, 3, 57); D(c, 4.5, 4.5, 1, -1); c.px[4 * 16 + 4] = nil; c.px[4 * 16 + 5] = nil
  c.px[5 * 16 + 4] = nil; c.px[5 * 16 + 5] = nil
  L(c, 6, 6, 12, 12, 58); L(c, 7, 6, 13, 12, 57)
  R(c, 10, 12, 2, 2, 57); R(c, 12, 10, 2, 2, 57)
end)
local function lamp(c, glass, glow)
  R(c, 4, 12, 8, 3, 36); R(c, 4, 12, 8, 1, 38)
  R(c, 5, 6, 6, 6, glass); P(c, 6, 7, 7)
  if glow then D(c, 8, 9, 1.5, 10); P(c, 8, 9, 7) end
  R(c, 5, 4, 6, 2, 36); L(c, 4, 4, 4, 11, 35); L(c, 11, 4, 11, 11, 35)
  L(c, 6, 1, 9, 1, 35); P(c, 5, 2, 35); P(c, 10, 2, 35); P(c, 5, 3, 35); P(c, 10, 3, 35)
end
item(17, function(c) lamp(c, 38, false) end)
item(18, function(c) lamp(c, 38, false); R(c, 5, 10, 6, 2, 57) end)
item(19, function(c) lamp(c, 59, true); R(c, 5, 10, 6, 2, 57) end)
local function matches(c, wet)
  R(c, 3, 8, 10, 6, 54); R(c, 3, 8, 10, 1, 30); R(c, 5, 10, 6, 2, 58)
  for i = 0, 2 do L(c, 5 + i * 2, 3, 5 + i * 2, 7, 43); P(c, 5 + i * 2, 2, 8) end
  if wet then P(c, 13, 3, 51); P(c, 13, 4, 50); P(c, 2, 5, 51); P(c, 2, 6, 50); P(c, 12, 14, 51) end
end
item(20, function(c) matches(c, true) end)
item(21, function(c) matches(c, false) end)
item(22, function(c) -- trowel
  L(c, 2, 13, 6, 9, 41); L(c, 3, 13, 7, 9, 42); L(c, 2, 14, 3, 14, 41)
  T(c, 6, 2, { "...ccc", "..cccc", ".ccccc", "cccccw", "cccww.", "ccww..", "cw...." }, { c = 37, w = 39 })
end)
item(23, function(c) -- worms in a scoop of soil
  R(c, 2, 10, 12, 4, 4); R(c, 3, 9, 10, 1, 4); R(c, 2, 13, 12, 1, 16)
  L(c, 4, 9, 6, 6, 14); L(c, 6, 6, 8, 8, 14); L(c, 8, 8, 10, 5, 14); L(c, 10, 5, 11, 7, 31)
  L(c, 5, 11, 9, 11, 31)
end)
item(24, function(c) -- flask of fish oil
  R(c, 4, 6, 8, 8, 57); R(c, 4, 6, 8, 2, 39); R(c, 5, 8, 2, 4, 58); R(c, 6, 2, 4, 4, 38); R(c, 6, 1, 4, 1, 41)
end)
item(25, function(c) -- knife
  L(c, 3, 12, 6, 9, 41); L(c, 4, 12, 7, 9, 40); R(c, 6, 8, 2, 2, 36)
  T(c, 7, 2, { ".....w", "....ww", "...wwc", "..wwc.", ".wwc..", "wwc..." }, { w = 39, c = 37 })
end)
item(26, function(c) -- coil of rope
  for r = 6, 3, -1 do D(c, 8, 8, r, r % 2 == 0 and 42 or 57) end
  D(c, 8, 8, 1.5, -1); c.px[8 * 16 + 8] = nil
  L(c, 12, 11, 14, 14, 42)
end)
item(27, function(c) -- folded sailcloth
  R(c, 2, 5, 12, 8, 31); R(c, 2, 5, 12, 2, 15); L(c, 2, 9, 13, 9, 22); P(c, 5, 11, 53); P(c, 10, 7, 53)
end)
item(28, function(c) -- twine
  D(c, 8, 9, 4, 22); D(c, 8, 9, 2, 42); L(c, 11, 6, 14, 2, 22); L(c, 4, 8, 12, 10, 41)
end)
item(29, function(c) -- wick
  for y = 2, 13 do P(c, 7 + (y % 3 == 0 and 1 or 0), y, 39); P(c, 8 - (y % 3 == 1 and 1 or 0), y, 7) end
  R(c, 6, 13, 4, 1, 22); P(c, 8, 1, 35)
end)
item(30, function(c) -- bent boot nail
  R(c, 4, 3, 5, 2, 37); L(c, 6, 5, 7, 11, 36); L(c, 7, 11, 10, 13, 36); P(c, 4, 3, 39)
end)
item(31, function(c) -- crowbar
  L(c, 3, 13, 11, 3, 54); L(c, 4, 13, 12, 3, 53); L(c, 11, 3, 13, 2, 54); P(c, 13, 3, 54); L(c, 2, 13, 4, 14, 54)
end)
item(32, function(c) -- the great lens
  D(c, 8, 8, 6.5, 50); D(c, 8, 8, 5, 51); D(c, 8, 8, 3, 50); D(c, 8, 8, 1.5, 51)
  P(c, 5, 5, 7); P(c, 6, 4, 7)
end)

-- ---------------------------------------------------------------- props
item(33, function(c) -- crate
  R(c, 1, 3, 14, 12, 42); R(c, 1, 3, 14, 1, 43); L(c, 1, 3, 14, 14, 41); L(c, 14, 3, 1, 14, 41)
  R(c, 1, 8, 14, 1, 41); P(c, 2, 4, 37); P(c, 13, 4, 37); P(c, 2, 13, 37); P(c, 13, 13, 37)
end)
item(34, function(c) -- sack
  T(c, 2, 4, {
    ".....kk.....", "....kssk....", "...ssssss...", "..ssssssss..", ".ssssSsssss.", "sssssssSssss",
    "ssSsssssssss", "ssssssssSsss", "ssssssssssss", ".ssssssssss.", }, { k = 41, s = 22, S = 5 })
  P(c, 6, 9, 53); P(c, 7, 9, 53); P(c, 6, 10, 53)
end)
item(35, function(c) -- barrel
  R(c, 3, 2, 10, 13, 41); R(c, 2, 4, 12, 9, 41); R(c, 3, 3, 10, 1, 42)
  R(c, 2, 5, 12, 1, 36); R(c, 2, 11, 12, 1, 36); L(c, 6, 2, 6, 14, 40); L(c, 10, 2, 10, 14, 40)
end)
item(36, function(c) -- valve wheel on a pipe
  R(c, 0, 10, 16, 3, 35); R(c, 0, 10, 16, 1, 37)
  D(c, 8, 7, 5, 54); D(c, 8, 7, 3.5, -1)
  for y = 0, 15 do for x = 0, 15 do if c.px[y * 16 + x] == -1 then c.px[y * 16 + x] = nil end end end
  L(c, 3, 7, 13, 7, 54); L(c, 8, 2, 8, 12, 54); D(c, 8, 7, 1, 20)
end)
item(37, function(c) -- iron ring set in rock
  R(c, 5, 1, 6, 5, 34); D(c, 8, 9, 5, 36); D(c, 8, 9, 3, -1)
  for y = 0, 15 do for x = 0, 15 do if c.px[y * 16 + x] == -1 then c.px[y * 16 + x] = nil end end end
  R(c, 7, 4, 2, 2, 35)
end)
item(38, function(c) -- gull nest with eggs
  R(c, 1, 9, 14, 4, 41); for x = 1, 14, 2 do L(c, x, 9, x + 2, 12, 55) end
  D(c, 6, 8, 2, 39); D(c, 10, 8, 2, 38); P(c, 5, 7, 7)
end)
item(39, function(c) -- fishing net with floats
  for i = 0, 15, 3 do L(c, i, 2, i + 4, 15, 22); L(c, i + 4, 2, i, 15, 22) end
  D(c, 3, 3, 1.5, 9); D(c, 12, 4, 1.5, 9)
end)

-- ---------------------------------------------------------------- people (16 x 32)
local function person(cell, rows, key)
  local c = new(1, 2)
  T(c, 0, 0, rows, key)
  outline(c, 0)
  place(c, cell)
end
local TAMSIN_TOP = {
  "................",
  "................",
  "......hhhh......",
  "....hhhhhhhh....",
  "...hhhhhhhhhh...",
  "...hhssssshhh...",
  "...hssssssshh...",
  "...hsessssesh...",
  "...hsssssssh....",
  "....ssssmsss....",
  ".....sssss......",
  "......sss.......",
  "....yyyyyyyy....",
  "...cyyyyyyyyc...",
  "..ccccyyyyccccc.",
  "..cccccyycccccc.",
  "..ccccccccccccc.",
  "..ccCcccccccCcc.",
  "..cCcccbbcccCcc.",
  "..sCcccbbcccCs..",
  "..s.cccccccc.s..",
  "....cccccccc....",
  "....pppppppp....",
}
local tk = { h = 41, s = 43, e = 0, m = 54, y = 58, c = 50, C = 49, b = 57, p = 17, B = 40 }
local function with(rows, extra)
  local out = {}
  for i, r in ipairs(rows) do out[i] = r end
  for _, r in ipairs(extra) do out[#out + 1] = r end
  return out
end
person(40, with(TAMSIN_TOP, {
  "....ppp..ppp....", "....ppp..ppp....", "....ppp..ppp....", "....ppp..ppp....", "....ppp..ppp....",
  "....BBB..BBB....", "...BBBB..BBBB...", "................", }), tk)
person(41, with(TAMSIN_TOP, {
  "...ppp....ppp...", "...ppp....ppp...", "..ppp......ppp..", "..ppp......ppp..", "..ppp......ppp..",
  "..BBB......BBB..", ".BBBB......BBBB.", "................", }), tk)
person(42, { -- Maud the fisher: oilskin hat and coat, grey braid
  "................",
  ".....yyyyyy.....",
  "....yyyyyyyy....",
  "..yyyyyyyyyyyy..",
  "....gssssssg....",
  "....gsesssesg...",
  "....gssssssg....",
  "....gsssmmssg...",
  ".....ssssss.g...",
  "......ssss..g...",
  "...YYYYYYYYYY...",
  "..YYYYYYYYYYYY..",
  "..YYYYyYYYYYYY..",
  "..YYYYyYYYYYYY..",
  "..YYYYYYYYYYYY..",
  "..sYYYYyYYYYYs..",
  "..sYYYYyYYYYYs..",
  "...YYYYYYYYYY...",
  "...YYYYYYYYYY...",
  "...YYYYyYYYYY...",
  "...YYYYYYYYYY...",
  "...YYYYYYYYYY...",
  "....pppppppp....",
  "....ppp..ppp....",
  "....ppp..ppp....",
  "....ppp..ppp....",
  "....bbb..bbb....",
  "....bbb..bbb....",
  "...bbbb..bbbb...",
  "................",
}, { y = 57, Y = 58, s = 31, e = 0, m = 53, g = 38, p = 49, b = 40 })
person(43, { -- Fen: a small child with a red cap
  "................",
  "................",
  "................",
  "................",
  "................",
  ".......rrrr.....",
  ".....rrrrrrr....",
  "....rrrrrrrrrr..",
  ".....hssssh.....",
  ".....sesses.....",
  ".....ssssss.....",
  ".....ssmmss.....",
  "......ssss......",
  ".....gggggg.....",
  "....gggggggg....",
  "....gggGgggg....",
  "...sggggGggggs..",
  "...sggggggggs...",
  "....gggggggg....",
  "....gggggggg....",
  ".....bbbbbb.....",
  ".....bb..bb.....",
  ".....ss..ss.....",
  ".....ss..ss.....",
  ".....ss..ss.....",
  ".....ss..ss.....",
  ".....kk..kk.....",
  "....kkk..kkk....",
  "................",
}, { r = 8, h = 4, s = 43, e = 0, m = 53, g = 47, G = 46, b = 41, k = 40 })
person(44, { -- Ivo the tinker: leather apron, goggles on his bald head, bushy beard
  "................",
  "................",
  "......ssss......",
  ".....ssssss.....",
  "....ooOssOoo....",
  "....ssssssss....",
  "....sesssses....",
  "....ssssssss....",
  "....bbssssbb....",
  "....bbbmmbbb....",
  ".....bbbbbb.....",
  "......bbbb......",
  "...cccccccccc...",
  "..cccaaaaaaccc..",
  "..ccaaaaaaaacc..",
  "..ccaaaaaaaacc..",
  "..scaaaAAaaacs..",
  "..s.aaaAAaaa.s..",
  "....aaaaaaaa....",
  "....aaaaaaaa....",
  "....aaaaaaaa....",
  "....pppppppp....",
  "....ppp..ppp....",
  "....ppp..ppp....",
  "....ppp..ppp....",
  "....ppp..ppp....",
  "....kkk..kkk....",
  "...kkkk..kkkkk..",
  "................",
}, { s = 31, o = 37, O = 51, e = 0, b = 39, m = 53, c = 54, a = 41, A = 36, p = 33, k = 16 })

-- door
do
  local c = new(1, 2)
  R(c, 1, 2, 14, 30, 41); R(c, 0, 0, 16, 3, 40); R(c, 0, 0, 1, 32, 40); R(c, 15, 0, 1, 32, 40)
  for x = 4, 12, 4 do L(c, x, 3, x, 31, 40) end
  R(c, 3, 10, 10, 1, 55); R(c, 3, 24, 10, 1, 55); R(c, 11, 17, 2, 2, 57)
  place(c, 45)
end
-- stove
do
  local c = new(1, 2)
  R(c, 6, 0, 4, 10, 34); R(c, 6, 0, 4, 1, 36)
  R(c, 1, 10, 14, 20, 33); R(c, 0, 10, 16, 2, 35); R(c, 2, 30, 2, 2, 33); R(c, 12, 30, 2, 2, 33)
  R(c, 3, 16, 10, 8, 32); R(c, 4, 18, 8, 5, 25); R(c, 5, 20, 6, 3, 9); R(c, 6, 21, 4, 2, 10)
  for x = 3, 12, 2 do P(c, x, 16, 35) end
  place(c, 46)
end
-- sail post with a torn sail
do
  local c = new(1, 2)
  R(c, 7, 0, 2, 32, 41); R(c, 2, 2, 12, 1, 40)
  T(c, 2, 3, {
    "ssssssssssss", "ssssssssssss", "sssssSssssss", "ssssssssssss", "sssssssssss.", "ssssSssssss.",
    "ssssssssss..", "sssssssss...", "ssssssss....", "sssSsss.....", "ssssss......", "sssss.......",
    "ssss........", "sss.........", }, { s = 31, S = 22 })
  R(c, 7, 3, 2, 14, 41)
  place(c, 47)
end

-- Odran in his bed (2x1)
do
  local c = new(2, 1)
  R(c, 0, 3, 3, 13, 41); R(c, 29, 6, 3, 10, 41); R(c, 0, 2, 4, 2, 42)
  R(c, 3, 8, 26, 6, 12); R(c, 3, 8, 26, 1, 51); R(c, 3, 14, 26, 2, 40)
  for x = 6, 28, 5 do L(c, x, 9, x, 13, 50) end
  R(c, 3, 6, 8, 4, 39) -- pillow
  T(c, 4, 1, { "..ggg...", ".gssssg.", "gsesssg.", "gsssssg.", ".bbbbb..", "..bbb...", }, { g = 38, s = 31, e = 0, b = 39 })
  R(c, 22, 6, 6, 3, 39); R(c, 22, 5, 6, 1, 7) -- splinted leg
  place(c, 56)
end
-- desk with logbook (2x1)
do
  local c = new(2, 1)
  R(c, 0, 4, 32, 3, 42); R(c, 0, 4, 32, 1, 43); R(c, 2, 7, 3, 9, 41); R(c, 27, 7, 3, 9, 41)
  R(c, 8, 7, 16, 5, 41); R(c, 14, 9, 4, 1, 57)
  R(c, 8, 1, 10, 3, 53); R(c, 9, 1, 8, 1, 59); R(c, 13, 1, 1, 3, 59)
  R(c, 22, 0, 2, 4, 39); P(c, 23, -1, 10)
  place(c, 58)
end
-- rowing boat (3x1)
do
  local c = new(3, 1)
  for x = 0, 47 do
    local d = math.abs(x - 23.5) / 24
    local top, bot = 4 + math.floor(d * d * 4), 12 - math.floor(d * d * 6)
    for y = top, bot do P(c, x, y, y == top and 42 or (y < 8 and 41 or 40)) end
  end
  R(c, 6, 7, 36, 1, 57)
  L(c, 30, 4, 38, 0, 42); L(c, 14, 4, 20, 1, 42)
  place(c, 60)
end
-- well
do
  local c = new(1, 1)
  R(c, 1, 8, 14, 8, 36); R(c, 1, 8, 14, 1, 38); for x = 1, 14, 4 do L(c, x, 9, x, 15, 34) end
  R(c, 1, 0, 2, 8, 41); R(c, 13, 0, 2, 8, 41); R(c, 0, 0, 16, 2, 53); R(c, 7, 2, 1, 5, 22); R(c, 6, 5, 3, 3, 41)
  place(c, 63)
end
-- oil tank (2x2)
do
  local c = new(2, 2)
  R(c, 2, 4, 28, 26, 54); R(c, 0, 6, 32, 22, 54); R(c, 2, 4, 28, 2, 30); R(c, 4, 8, 3, 18, 30)
  R(c, 0, 12, 32, 1, 53); R(c, 0, 22, 32, 1, 53); R(c, 4, 30, 4, 2, 34); R(c, 24, 30, 4, 2, 34)
  R(c, 13, 0, 6, 4, 36); R(c, 20, 15, 8, 4, 59); R(c, 21, 16, 6, 2, 57)
  place(c, 64)
end
-- tool shed (2x2)
do
  local c = new(2, 2)
  for y = 0, 9 do R(c, 15 - y * 1.6, y, 2 + y * 3.2, 1, 53) end
  R(c, 2, 10, 28, 22, 41); for x = 2, 30, 4 do L(c, x, 10, x, 31, 40) end
  R(c, 11, 16, 10, 16, 40); R(c, 12, 17, 8, 15, 55); P(c, 18, 24, 57)
  R(c, 4, 14, 5, 5, 38); R(c, 6, 14, 1, 5, 40)
  place(c, 66)
end
-- the great lantern, dark and lit (2x2)
local function lantern(cell, lit)
  local c = new(2, 2)
  R(c, 4, 26, 24, 6, 34); R(c, 4, 26, 24, 1, 37); R(c, 8, 22, 16, 4, 36)
  R(c, 6, 6, 20, 16, lit and 59 or 49); R(c, 6, 6, 20, 1, 37)
  for x = 6, 26, 5 do L(c, x, 6, x, 21, 36) end
  if lit then D(c, 16, 14, 6, 10); D(c, 16, 14, 3, 7) else D(c, 16, 14, 5, 48); R(c, 15, 15, 2, 6, 33) end
  for y = 0, 5 do R(c, 16 - y * 2, y, y * 4 + 1, 1, 36) end
  R(c, 15, 0, 2, 1, 38)
  place(c, cell)
end
lantern(68, false)
lantern(70, true)

item(81, function(c) -- gull
  T(c, 2, 4, { "......kk....", "..wwwwwwk...", "wwwwwwwwww..", "...wwwwwwwy.", "....gg......", "....y..y....", },
    { w = 39, k = 0, g = 37, y = 9 })
end)
do -- signpost
  local c = new(1, 1)
  R(c, 7, 2, 2, 14, 41); R(c, 1, 3, 13, 4, 42); P(c, 14, 4, 42); P(c, 14, 5, 42); P(c, 15, 4, 42)
  R(c, 2, 8, 12, 4, 42); P(c, 1, 9, 42); P(c, 1, 10, 42); P(c, 0, 9, 42)
  R(c, 3, 4, 9, 1, 40); R(c, 4, 9, 9, 1, 40)
  outline(c, 16)
  place(c, 82)
end
do -- hanging rope segment
  local c = new(1, 1)
  for y = 0, 15 do P(c, 7 + (y % 4 < 2 and 0 or 1), y, 57); P(c, 8 - (y % 4 < 2 and 0 or 1), y, 42) end
  place(c, 83)
end
do -- notice board
  local c = new(1, 1)
  R(c, 1, 1, 14, 10, 41); R(c, 2, 2, 12, 8, 42); R(c, 3, 3, 4, 5, 39); R(c, 8, 4, 5, 4, 7)
  L(c, 9, 5, 12, 5, 35); L(c, 4, 5, 6, 5, 35); R(c, 3, 11, 2, 5, 41); R(c, 11, 11, 2, 5, 41)
  place(c, 84)
end
do -- workshop sign: a cog
  local c = new(1, 1)
  R(c, 0, 0, 16, 1, 40); L(c, 3, 1, 3, 3, 40); L(c, 12, 1, 12, 3, 40)
  R(c, 1, 3, 14, 12, 41); R(c, 2, 4, 12, 10, 42)
  D(c, 8, 9, 4, 57); D(c, 8, 9, 1.5, 41); R(c, 7, 4, 2, 2, 57); R(c, 7, 13, 2, 1, 57); R(c, 3, 8, 2, 2, 57); R(c, 12, 8, 2, 2, 57)
  place(c, 85)
end
do -- Odran's face for the talk box
  local c = new(1, 1)
  T(c, 0, 0, {
    "................",
    ".....gggggg.....",
    "...gggggggggg...",
    "..gggssssssggg..",
    "..ggssssssssgg..",
    "..gsWWssssWWsg..",
    "..gssessssessg..",
    "..gssssssssssg..",
    "...sssssnssss...",
    "...sWWWWWWWWs...",
    "...WWWmmmmWWW...",
    "....WWWWWWWW....",
    ".....WWWWWW.....",
    "......WWWW......",
    "................",
    "................",
  }, { g = 38, s = 31, W = 39, e = 0, n = 30, m = 53 })
  outline(c, 0)
  place(c, 86)
end
item(87, function(c) -- sparkle
  L(c, 8, 2, 8, 14, 10); L(c, 2, 8, 14, 8, 10); L(c, 5, 5, 11, 11, 58); L(c, 11, 5, 5, 11, 58); P(c, 8, 8, 7)
end)

return { cart = "hollow_lantern", rows = 11, sprites = S }
