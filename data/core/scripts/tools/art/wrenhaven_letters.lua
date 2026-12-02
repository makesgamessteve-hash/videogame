-- Pixel art for Wrenhaven Letters (CC BY 4.0). Four portraits, 48x64 each, painted from a few
-- shapes: person k (0 Hedda, 1 Elias, 2 Mira, 3 Jonah) uses sheet rows 4k..4k+3 in columns 0-5:
-- head "calm" at cell 32k, head "glad" at 32k+3, head "sad" at 32k+16 (each 3x2 cells) and the
-- body at 32k+19 (3x2). Columns 6-7 hold scenery: 6 pigeonholes, 7 lit window, 14/22 pine tree,
-- 15 letter, 23 mug, 30 crate, 31 snowflake, 38 lamp, 39 dark window, 46/54 church tower.
local lib = require("tools.art.lib")
local fn = lib.fn

local function new(wc, hc) return { w = wc * 16, h = hc * 16, wc = wc, hc = hc, px = {} } end
local function P(c, x, y, col)
  x, y = math.floor(x + 0.5), math.floor(y + 0.5 + (c.dy or 0))
  if x >= 0 and y >= 0 and x < c.w and y < c.h then c.px[y * c.w + x] = col end
end
local function R(c, x, y, w, h, col) for yy = y, y + h - 1 do for xx = x, x + w - 1 do P(c, xx, yy, col) end end end
local function E(c, cx, cy, rx, ry, col) -- filled ellipse
  for yy = math.floor(cy - ry), math.ceil(cy + ry) do
    for xx = math.floor(cx - rx), math.ceil(cx + rx) do
      if ((xx - cx) / rx) ^ 2 + ((yy - cy) / ry) ^ 2 <= 1.0 then P(c, xx, yy, col) end
    end
  end
end
local function L(c, x0, y0, x1, y1, col)
  local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
  for i = 0, n do P(c, x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, col) end
end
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
-- copy a block of cells (x0, y0 in cells, w x h cells) of canvas c to the sheet at cell `first`
local function place(c, first, x0, y0, w, h)
  for r = 0, h - 1 do
    for q = 0, w - 1 do
      S[first + r * 8 + q] = fn(function(x, y) return c.px[((y0 + r) * 16 + y) * c.w + (x0 + q) * 16 + x] or -1 end)
    end
  end
end

-- p = { skin, skin_dark, hair, hair_dark, coat, coat_dark, trim, eyes, style, glasses, beard, old }
local function portrait(p, mood)
  local c = new(3, 4)
  local sk, sd, h, hd = p.skin, p.skin_dark, p.hair, p.hair_dark
  c.dy = -6 -- shoulders close under the chin
  -- body
  E(c, 24, 64, 23, 22, p.coat)
  R(c, 2, 52, 44, 18, p.coat)
  L(c, 24, 44, 24, 63, p.coat_dark)
  E(c, 24, 46, 7, 4, p.trim)
  if p.style == "shawl" then
    E(c, 24, 50, 20, 8, p.trim); L(c, 8, 50, 40, 50, p.coat_dark)
    for x = 10, 38, 4 do P(c, x, 57, p.coat_dark) end
  elseif p.style == "beard" then
    R(c, 14, 46, 20, 18, 39); R(c, 14, 46, 20, 1, 38); P(c, 18, 52, 36); P(c, 30, 52, 36)
  else
    L(c, 18, 44, 24, 54, p.trim); L(c, 30, 44, 24, 54, p.trim)
  end
  if p.badge then R(c, 33, 50, 4, 3, 57); P(c, 34, 51, 59) end
  c.dy = 0
  R(c, 20, 28, 8, 8, sd) -- neck
  c.dy = -8 -- the head sits high, so the whole face fits in the top two rows of cells
  -- hair behind the head
  if p.style == "shawl" then E(c, 24, 28, 15, 13, h) end
  if p.style == "bun" then E(c, 24, 9, 7, 6, h); E(c, 24, 9, 4, 3, hd) end
  -- head
  E(c, 24, 25, 12, 14, sk)
  E(c, 12, 26, 2, 3, sd); E(c, 36, 26, 2, 3, sd)
  -- hair on top
  if p.style == "bun" or p.style == "shawl" then
    E(c, 24, 15, 13, 7, h); R(c, 11, 15, 3, 10, h); R(c, 34, 15, 3, 10, h)
    L(c, 17, 13, 24, 11, hd); L(c, 31, 13, 24, 11, hd)
  elseif p.style == "short" then
    E(c, 24, 14, 13, 7, h); R(c, 11, 14, 3, 8, h); R(c, 34, 14, 3, 6, h)
    for x = 13, 35, 3 do P(c, x, 20, h); P(c, x + 1, 19, h) end
    L(c, 15, 10, 30, 9, hd)
  elseif p.style == "beard" then
    E(c, 24, 14, 12, 5, hd); R(c, 12, 14, 3, 7, h); R(c, 33, 14, 3, 7, h)
    E(c, 24, 34, 11, 6, h); E(c, 24, 31, 9, 3, sk) -- beard around the mouth
    R(c, 16, 28, 16, 2, h)
  end
  -- face
  local ey = 25
  local brow = p.style == "beard" and h or hd
  if mood == 2 then L(c, 15, ey - 4, 20, ey - 5, brow); L(c, 28, ey - 5, 33, ey - 4, brow)
  else L(c, 15, ey - 5, 20, ey - 5, brow); L(c, 28, ey - 5, 33, ey - 5, brow) end
  if mood == 1 then
    L(c, 16, ey, 18, ey - 1, 0); L(c, 18, ey - 1, 20, ey, 0); L(c, 28, ey, 30, ey - 1, 0); L(c, 30, ey - 1, 32, ey, 0)
    P(c, 15, ey + 3, 14); P(c, 16, ey + 3, 14); P(c, 32, ey + 3, 14); P(c, 33, ey + 3, 14)
  else
    R(c, 16, ey - 1, 4, 3, 7); R(c, 28, ey - 1, 4, 3, 7)
    R(c, 17, ey - 1, 2, 3, p.eyes); R(c, 29, ey - 1, 2, 3, p.eyes); P(c, 17, ey - 1, 0); P(c, 29, ey - 1, 0)
    if mood == 2 then P(c, 18, ey + 3, 51) end
  end
  L(c, 24, ey + 1, 23, ey + 5, sd); P(c, 24, ey + 5, sd) -- nose
  local my = ey + 9
  if mood == 1 then
    L(c, 19, my - 1, 21, my + 1, 53); L(c, 21, my + 1, 27, my + 1, 53); L(c, 27, my + 1, 29, my - 1, 53)
    R(c, 22, my + 2, 4, 1, 30)
  elseif mood == 2 then
    L(c, 20, my + 1, 22, my, 53); L(c, 22, my, 26, my, 53); L(c, 26, my, 28, my + 1, 53)
  else
    L(c, 21, my, 27, my, 53)
  end
  if p.old then L(c, 14, ey + 4, 16, ey + 6, sd); L(c, 34, ey + 4, 32, ey + 6, sd); L(c, 19, 14 + 4, 29, 14 + 4, sd) end
  if p.glasses then
    for _, gx in ipairs({ 18, 30 }) do
      L(c, gx - 4, ey - 3, gx + 3, ey - 3, p.glasses); L(c, gx - 4, ey + 3, gx + 3, ey + 3, p.glasses)
      L(c, gx - 4, ey - 3, gx - 4, ey + 3, p.glasses); L(c, gx + 3, ey - 3, gx + 3, ey + 3, p.glasses)
    end
    L(c, 22, ey - 2, 25, ey - 2, p.glasses)
  end
  c.dy = 0
  outline(c, 0)
  return c
end

local PEOPLE = {
  { skin = 31, skin_dark = 30, hair = 38, hair_dark = 37, coat = 45, coat_dark = 44, trim = 39, eyes = 49,
    style = "bun", glasses = 57, old = true, badge = true }, -- Hedda, the postmistress
  { skin = 43, skin_dark = 42, hair = 25, hair_dark = 20, coat = 49, coat_dark = 48, trim = 7, eyes = 3,
    style = "short", glasses = 34 }, -- Elias, the teacher
  { skin = 15, skin_dark = 31, hair = 39, hair_dark = 38, coat = 61, coat_dark = 60, trim = 29, eyes = 28,
    style = "shawl", old = true }, -- Mira by the pines
  { skin = 42, skin_dark = 41, hair = 41, hair_dark = 40, coat = 54, coat_dark = 53, trim = 39, eyes = 40,
    style = "beard" }, -- Jonah, the innkeeper
}
for k, p in ipairs(PEOPLE) do
  local base = (k - 1) * 32
  local calm, glad, sad = portrait(p, 0), portrait(p, 1), portrait(p, 2)
  place(calm, base, 0, 0, 3, 2)
  place(glad, base + 3, 0, 0, 3, 2)
  place(sad, base + 16, 0, 0, 3, 2)
  place(calm, base + 19, 0, 2, 3, 2)
end

-- ---------------------------------------------------------------- scenery
local function cell(n, paint)
  local c = new(1, 1)
  paint(c)
  place(c, n, 0, 0, 1, 1)
end
local H = lib.hash
cell(6, function(c) -- pigeonholes with letters
  R(c, 0, 0, 16, 16, 40)
  for _, q in ipairs({ { 1, 1 }, { 9, 1 }, { 1, 9 }, { 9, 9 } }) do
    R(c, q[1], q[2], 6, 6, 16)
    if H(q[1], q[2], 1) < 0.7 then R(c, q[1] + 1, q[2] + 2, 4, 4, H(q[1], q[2], 2) < 0.5 and 7 or 59) end
  end
end)
local function window(c, lit)
  R(c, 2, 1, 12, 14, 40); R(c, 3, 2, 10, 12, lit and 58 or 49)
  if lit then R(c, 3, 2, 10, 3, 59) end
  R(c, 7, 2, 2, 12, 40); R(c, 3, 7, 10, 2, 40); R(c, 1, 14, 14, 2, 39)
end
cell(7, function(c) window(c, true) end)
cell(39, function(c) window(c, false) end)
do -- pine tree, 1x2
  local c = new(1, 2)
  for y = 0, 26 do
    local w = 2 + (y % 9) * 0.6 + y * 0.18
    R(c, 8 - w, y + 1, w * 2, 1, (y % 9 < 2) and 46 or 45)
    if y % 9 == 0 then R(c, 8 - w + 1, y + 1, w * 2 - 2, 1, 39) end
  end
  R(c, 7, 27, 2, 5, 41)
  place(c, 14, 0, 0, 1, 2)
end
cell(15, function(c) -- letter
  R(c, 1, 3, 14, 10, 7); L(c, 1, 3, 8, 8, 38); L(c, 14, 3, 8, 8, 38); R(c, 11, 4, 3, 3, 8)
  L(c, 1, 12, 14, 12, 38)
end)
cell(23, function(c) -- mug
  R(c, 4, 6, 7, 8, 39); R(c, 4, 6, 7, 1, 7); R(c, 5, 7, 5, 1, 41); R(c, 11, 8, 2, 1, 39); R(c, 12, 8, 1, 4, 39)
  R(c, 11, 11, 2, 1, 39); P(c, 6, 3, 38); P(c, 7, 2, 38); P(c, 8, 4, 38)
end)
cell(30, function(c) -- crate of forms
  R(c, 0, 4, 16, 12, 42); R(c, 0, 4, 16, 1, 43); L(c, 0, 4, 15, 15, 41); R(c, 0, 9, 16, 1, 41)
  R(c, 3, 1, 10, 3, 7); R(c, 4, 0, 8, 1, 39)
end)
cell(31, function(c) -- snowflake
  L(c, 8, 1, 8, 15, 51); L(c, 1, 8, 15, 8, 51); L(c, 3, 3, 13, 13, 7); L(c, 13, 3, 3, 13, 7); P(c, 8, 8, 7)
end)
cell(38, function(c) -- oil lamp
  R(c, 5, 12, 6, 3, 57); R(c, 6, 4, 4, 8, 59); R(c, 7, 6, 2, 4, 10); P(c, 7, 7, 7); R(c, 5, 3, 6, 1, 56)
  L(c, 8, 0, 8, 3, 34)
end)
do -- church tower, 1x2
  local c = new(1, 2)
  for y = 0, 9 do R(c, 8 - y * 0.6, y, y * 1.2 + 1, 1, 53) end
  R(c, 3, 10, 10, 22, 37); R(c, 3, 10, 1, 22, 38); R(c, 6, 14, 4, 6, 16); R(c, 7, 13, 2, 1, 16)
  R(c, 6, 24, 4, 8, 41); P(c, 8, 0, 58)
  place(c, 46, 0, 0, 1, 2)
end

return { cart = "wrenhaven_letters", rows = 16, sprites = S }
