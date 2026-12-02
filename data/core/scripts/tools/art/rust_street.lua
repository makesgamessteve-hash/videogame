-- Pixel art for Rust Street (CC BY 4.0).
-- People are 16x32 (two cells, one above the other). Character c owns cells c*16 .. c*16+15:
-- pose p is drawn at cell c*16+p (top) and c*16+p+8 (bottom).
--   c 0 you: idle, walk, walk, jab, hook, kick, hurt, grab
--   c 1 you: jump, spin, pipe idle, pipe swing, throw, -, -, -
--   c 2 thug, c 3 knife, c 4 heavy, c 5 runner: idle, walk, walk, attack, attack 2, hurt, -, -
-- Bosses are 32x48 (2x3 cells): boss b pose k at cell (12 + 3b) * 8 + 2k (idle, walk, attack, hurt).
-- Row 21: lying down (2x1 cells): you, thug, knife, heavy; row 22: runner, boss 1, boss 2, boss 3.
-- Row 23 on: props (lamp: 195 top, 204 pole), items, effects and the street tiles of the three stages.
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- ---------------------------------------------------------------- people
-- A person is drawn with boxes in "unit" coordinates of a 16x32 figure facing right, then scaled
-- (s = 1 for everyone, 1.5 for bosses) into a w x h grid with the feet at the bottom. A dark
-- outline is added around the shape at the end.
local function person(look, pose, s, w, h)
  s, w, h = s or 1, w or 16, h or 32
  local g = {}
  for y = 0, h - 1 do g[y] = {} end
  local cx = w / 2
  local function box(x0, y0, x1, y1, c)
    local px0 = math.floor(cx + (x0 - 8) * s + 0.5)
    local px1 = math.floor(cx + (x1 + 1 - 8) * s + 0.5) - 1
    local py0 = math.floor(h - (32 - y0) * s + 0.5)
    local py1 = math.floor(h - (32 - (y1 + 1)) * s + 0.5) - 1
    for y = math.max(0, py0), math.min(h - 1, py1) do
      for x = math.max(0, px0), math.min(w - 1, px1) do g[y][x] = c end
    end
  end
  local L = look
  local lean = (pose == "hurt") and -1 or 0
  local fat = L.fat and 2 or 0
  -- legs
  local function leg(x0, y0, x1, y1, shoe_x0, shoe_x1, shoe_y)
    box(x0, y0, x1, y1, L.pants)
    box(shoe_x0, shoe_y, shoe_x1, shoe_y + 1, L.shoes)
  end
  if pose == "walk1" then
    leg(4, 19, 6, 29, 3, 6, 30); leg(10, 19, 12, 29, 10, 13, 30)
  elseif pose == "walk2" then
    leg(6, 19, 8, 29, 6, 9, 30); leg(8, 19, 10, 29, 8, 11, 30)
  elseif pose == "kick" then
    leg(5, 19, 7, 29, 4, 7, 30); box(8, 17, 14, 19, L.pants); box(14, 16, 15, 20, L.shoes)
  elseif pose == "jump" then
    leg(5, 19, 7, 25, 5, 8, 26); leg(9, 19, 11, 23, 10, 13, 24)
  else
    leg(5, 19, 7, 29, 4, 7, 30); leg(9, 19, 11, 29, 9, 12, 30)
  end
  -- body
  box(5 - fat + lean, 9, 10 + fat + lean, 17, L.shirt)
  if L.trim then box(5 - fat + lean, 9, 5 - fat + lean, 17, L.trim); box(10 + fat + lean, 9, 10 + fat + lean, 17, L.trim) end
  box(5 - fat + lean, 18, 10 + fat + lean, 18, L.belt or L.pants)
  -- head
  local hx = lean * 2
  box(6 + hx, 2, 10 + hx, 8, L.skin)
  box(5 + hx, 1, 10 + hx, 2, L.hair)
  box(5 + hx, 3, 6 + hx, 5, L.hair)
  if L.hat then box(4 + hx, 0, 11 + hx, 2, L.hat) end
  if L.band then box(6 + hx, 3, 10 + hx, 3, L.band) end
  if L.beard then box(7 + hx, 7, 10 + hx, 8, L.beard) end
  if L.mohawk then box(7 + hx, -1, 8 + hx, 1, L.mohawk) end
  box(9 + hx, 4, 9 + hx, 5, 0)
  -- arms
  local arm, fist = L.arm or L.shirt, L.fist or L.skin
  if pose == "jab" or pose == "pipe_swing" then
    box(4, 10, 6, 14, arm); box(6, 13, 8, 14, fist)
    box(9, 10, 14, 11, arm); box(14, 9, 15, 12, fist)
  elseif pose == "hook" then
    box(8, 9, 9, 13, arm); box(7, 12, 8, 14, fist)
    box(6, 11, 13, 12, arm); box(13, 10, 15, 13, fist)
  elseif pose == "grab" or pose == "throw" then
    box(9, 10, 14, 11, arm); box(9, 13, 14, 14, arm); box(14, 10, 15, 14, fist)
  elseif pose == "spin" then
    box(0, 10, 15, 11, arm); box(0, 9, 1, 12, fist); box(14, 9, 15, 12, fist)
  elseif pose == "hurt" then
    box(2, 5, 4, 10, arm); box(2, 3, 4, 4, fist); box(9, 6, 11, 10, arm); box(10, 4, 12, 5, fist)
  elseif pose == "attack" then
    if L.weapon == "knife" then
      box(9, 6, 12, 10, arm); box(11, 5, 13, 7, fist); box(13, 2, 14, 5, 7)
    elseif L.weapon == "pipe" then
      box(9, 9, 13, 11, arm); box(13, 8, 14, 12, fist)
    else
      box(4, 10, 6, 14, arm); box(6, 13, 8, 14, fist)
      box(9, 10, 14, 11, arm); box(14, 9, 15, 12, fist)
    end
  elseif pose == "attack2" then
    box(4, 9, 6, 15, arm); box(9, 11, 13, 13, arm); box(13, 10, 15, 14, fist)
  else -- idle, walk, jump, kick, pipe_idle: a guard
    box(4, 10, 6, 15, arm); box(5, 15, 7, 16, fist)
    box(9, 10, 10, 13, arm); box(10, 11, 12, 12, arm); box(12, 10, 13, 12, fist)
  end
  -- weapons in hand
  if pose == "pipe_idle" then box(12, 2, 13, 10, 37) end
  if pose == "pipe_swing" then box(15, 7, 15, 13, 37); box(12, 8, 14, 9, 37) end
  if L.weapon == "pipe" and pose == "attack" then box(14, 9, 15, 10, 37) end
  if L.weapon == "knife" and (pose == "idle" or pose == "walk1" or pose == "walk2") then box(13, 9, 13, 11, 7) end
  -- outline
  local out = {}
  for y = 0, h - 1 do
    out[y] = {}
    for x = 0, w - 1 do
      local c = g[y][x]
      if not c then
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local r = g[y + d[2]]
          if r and r[x + d[1]] then c = 32 end
        end
      end
      out[y][x] = c or -1
    end
  end
  return out
end

-- Lying down: a 32x16 person on the ground, head to the left (a grid like person's).
local function lying(L)
  local g = {}
  local top = L.fat and 6 or 8
  for y = 0, 15 do
    g[y] = {}
    for x = 0, 31 do
      local c = -1
      if x >= 1 and x <= 6 and y >= 8 and y <= 14 then c = (x <= 2) and L.hair or L.skin
      elseif x >= 7 and x <= 18 and y >= top and y <= 14 then c = L.shirt
      elseif x >= 19 and x <= 28 and y >= 10 and y <= 14 then c = L.pants
      elseif x >= 29 and x <= 30 and y >= 9 and y <= 14 then c = L.shoes
      elseif y == 15 and x >= 1 and x <= 30 then c = 32 end
      g[y][x] = c
    end
  end
  return g
end

-- Cut a w x h grid into the sheet cells it covers.
local placed = {}
local function place(grid, cell, cw, ch)
  for j = 0, ch - 1 do
    for i = 0, cw - 1 do
      placed[cell + j * 8 + i] = fn(function(x, y) return grid[j * 16 + y][i * 16 + x] end)
    end
  end
end

local LOOKS = {
  you = { skin = 43, hair = 0, shirt = 8, trim = 24, pants = 50, belt = 33, shoes = 33, band = 7, fist = 7 },
  thug = { skin = 15, hair = 15, shirt = 46, pants = 36, shoes = 33, arm = 15 },
  knife = { skin = 42, hair = 4, shirt = 61, trim = 60, pants = 33, shoes = 32, weapon = "knife" },
  heavy = { skin = 41, hair = 41, shirt = 25, pants = 40, shoes = 32, arm = 41, fat = true, beard = 32 },
  runner = { skin = 15, hair = 14, shirt = 10, trim = 58, pants = 51, shoes = 7, mohawk = 14 },
  boss1 = { skin = 42, hair = 0, shirt = 37, trim = 36, pants = 36, shoes = 32, hat = 10, fat = true, arm = 42 },
  boss2 = { skin = 15, hair = 8, shirt = 62, trim = 63, pants = 32, shoes = 54, weapon = "knife" },
  boss3 = { skin = 43, hair = 38, shirt = 1, trim = 48, pants = 17, shoes = 32, fat = true, beard = 38, weapon = "pipe" },
}

local function char_row(c, look, poses)
  for p, pose in ipairs(poses) do
    if pose then place(person(look, pose), c * 16 + p - 1, 1, 2) end
  end
end
char_row(0, LOOKS.you, { "idle", "walk1", "walk2", "jab", "hook", "kick", "hurt", "grab" })
char_row(1, LOOKS.you, { "jump", "spin", "pipe_idle", "pipe_swing", "throw" })
char_row(2, LOOKS.thug, { "idle", "walk1", "walk2", "attack", "attack2", "hurt" })
char_row(3, LOOKS.knife, { "idle", "walk1", "walk2", "attack", "attack2", "hurt" })
char_row(4, LOOKS.heavy, { "idle", "walk1", "walk2", "attack", "attack2", "hurt" })
char_row(5, LOOKS.runner, { "idle", "walk1", "walk2", "kick", "attack2", "hurt" })
for b, look in ipairs({ LOOKS.boss1, LOOKS.boss2, LOOKS.boss3 }) do
  for k, pose in ipairs({ "idle", "walk1", "attack", "hurt" }) do
    place(person(look, pose, 1.5, 32, 48), (12 + 3 * (b - 1)) * 8 + 2 * (k - 1), 2, 3)
  end
end
for i, look in ipairs({ LOOKS.you, LOOKS.thug, LOOKS.knife, LOOKS.heavy }) do place(lying(look), 168 + 2 * (i - 1), 2, 1) end
for i, look in ipairs({ LOOKS.runner, LOOKS.boss1, LOOKS.boss2, LOOKS.boss3 }) do place(lying(look), 176 + 2 * (i - 1), 2, 1) end

-- ---------------------------------------------------------------- props and effects (row 23: 184..)
placed[184] = fn(function(x, y) -- crate
  if y < 3 or x < 1 or x > 14 then return -1 end
  if x == 1 or x == 14 or y == 3 or y == 15 then return 40 end
  if math.abs((x - 1) - (y - 3)) <= 0 or math.abs((14 - x) - (y - 3)) <= 0 then return 41 end
  return (y % 4 == 0) and 41 or 42
end)
placed[185] = fn(function(x, y) -- broken crate
  if y < 11 or x < 1 or x > 14 then return -1 end
  if hash(x, y, 5) < 0.3 then return -1 end
  return (x + y) % 3 == 0 and 40 or 42
end)
placed[186] = fn(function(x, y) -- apple
  local d = math.sqrt((x - 7.5) ^ 2 + (y - 10) ^ 2)
  if x == 8 and y >= 4 and y <= 6 then return 4 end
  if x >= 9 and x <= 10 and y == 5 then return 11 end
  if d < 1.5 and x < 8 and y < 10 then return 7 end
  if d < 4.5 then return 8 end
  return -1
end)
placed[187] = fn(function(x, y) -- roast on a plate
  if y >= 13 and y <= 14 and x >= 1 and x <= 14 then return y == 13 and 7 or 6 end
  local d = math.sqrt(((x - 7) / 1.4) ^ 2 + (y - 9.5) ^ 2)
  if x >= 11 and x <= 14 and y >= 7 and y <= 8 then return 7 end
  if d < 3.6 then return (y < 8 and x < 7) and 9 or 4 end
  return -1
end)
placed[188] = fn(function(x, y) -- a pipe on the ground
  if y >= 11 and y <= 12 and x >= 1 and x <= 14 then return y == 11 and 38 or 36 end
  if (x == 1 or x == 14) and y >= 10 and y <= 13 then return 37 end
  return -1
end)
placed[189] = fn(function(x, y) -- thrown knife (flying right)
  if y == 7 and x >= 3 and x <= 13 then return x >= 8 and 7 or 4 end
  if y == 8 and x >= 8 and x <= 12 then return 38 end
  return -1
end)
placed[190] = fn(function(x, y) -- shock wave
  local d = math.abs(x - 8) * 0.5 + (15 - y)
  if d < 3 then return 7 end
  if d < 6 then return 10 end
  if d < 9 and hash(x, y, 9) < 0.7 then return 9 end
  return -1
end)
placed[191] = fn(function(x, y) -- hit star
  local dx, dy = math.abs(x - 7.5), math.abs(y - 7.5)
  if dx + dy < 2.5 then return 7 end
  if (dx < 1 and dy < 7) or (dy < 1 and dx < 7) then return 10 end
  if math.abs(dx - dy) < 0.8 and dx < 5 then return 9 end
  return -1
end)
placed[192] = fn(function(x, y) -- blood splat (drawn only with GORE)
  local d = math.sqrt((x - 7.5) ^ 2 + ((y - 12) * 2.2) ^ 2) + hash(x, y, 12) * 2.5
  if y < 8 then return -1 end
  if d < 4 then return 53 end
  if d < 6.5 then return 52 end
  return -1
end)
placed[193] = fn(function(x, y) -- GO arrow
  if y < 3 or y > 12 then return -1 end
  if x <= 8 and y >= 6 and y <= 9 then return 10 end
  if x >= 8 and x - 8 <= 7 - math.abs(y - 7.5) then return 10 end
  return -1
end)
placed[194] = fn(function(x, y) -- heart icon (HUD life)
  if x > 8 or y > 8 then return -1 end
  local a = math.sqrt((x - 2) ^ 2 + (y - 2.5) ^ 2) < 2.2
  local b = math.sqrt((x - 6) ^ 2 + (y - 2.5) ^ 2) < 2.2
  local c = y >= 2 and math.abs(x - 4) <= 7 - y
  if a or b or c then return (x == 2 and y == 2) and 7 or 8 end
  return -1
end)
placed[195] = fn(function(x, y) -- lamp post (top part)
  if y <= 3 and x >= 3 and x <= 12 then return y == 3 and 23 or 33 end
  if x >= 7 and x <= 8 then return 33 end
  return -1
end)
placed[204] = fn(function(x, y) -- lamp post (pole)
  if x >= 7 and x <= 8 then return x == 7 and 34 or 33 end
  if y >= 13 and x >= 5 and x <= 10 then return 33 end
  return -1
end)

-- ---------------------------------------------------------------- street tiles (rows 24..26)
-- per stage: wall, window, door, sign; then the shared pavement and road.
local STAGE = {
  { wall = { 54, 20 }, mortar = 52, frame = 40, glass = { 49, 56 }, door = 41, sign = { 9, 10 } },   -- brick harbour
  { wall = { 17, 1 }, mortar = 48, frame = 61, glass = { 60, 14 }, door = 29, sign = { 14, 63 } },   -- neon market
  { wall = { 35, 34 }, mortar = 33, frame = 55, glass = { 25, 9 }, door = 20, sign = { 57, 58 } },   -- foundry
}
for st, S in ipairs(STAGE) do
  local base = 192 + st * 8 -- cells 200, 208, 216
  local function wall(x, y)
    if S.wall[1] == 17 then -- panels for the market
      if x == 0 or y == 0 then return S.mortar end
      return hash(x // 4, y // 4, st) < 0.2 and S.wall[2] or S.wall[1]
    end
    if y % 4 == 3 or (x + (y // 4) * 4) % 8 == 7 then return S.mortar end
    return hash(x // 8, y // 4, st + 20) < 0.5 and S.wall[1] or S.wall[2]
  end
  placed[base] = fn(wall)
  placed[base + 1] = fn(function(x, y) -- window
    if x < 2 or x > 13 or y < 2 or y > 13 then return wall(x, y) end
    if x == 2 or x == 13 or y == 2 or y == 13 or x == 7 or x == 8 or y == 7 then return S.frame end
    return (x + y < 14) and S.glass[2] or S.glass[1]
  end)
  placed[base + 2] = fn(function(x, y) -- door
    if x < 3 or x > 12 or y < 1 then return wall(x, y) end
    if x == 3 or x == 12 or y == 1 then return S.frame end
    if x == 10 and y == 9 then return 10 end
    return (x == 7 or x == 8) and S.frame or S.door
  end)
  placed[base + 3] = fn(function(x, y) -- sign
    if y < 4 or y > 11 then return wall(x, y) end
    if y == 4 or y == 11 then return S.sign[2] end
    return (hash(x // 2, y // 2, st + 40) < 0.5) and S.sign[1] or 0
  end)
end
placed[196] = fn(function(x, y) -- pavement
  if y == 0 then return 38 end
  if x == 0 or y == 8 then return 36 end
  return hash(x, y, 30) < 0.08 and 36 or 37
end)
placed[197] = fn(function(x, y) -- road
  return hash(x, y, 31) < 0.1 and 34 or 33
end)
placed[198] = fn(function(x, y) -- road with a lane line
  if y >= 7 and y <= 8 and x >= 2 and x <= 11 then return 23 end
  return hash(x, y, 31) < 0.1 and 34 or 33
end)
placed[199] = fn(function(x, y) -- curb
  if y <= 2 then return 39 end
  if y <= 4 then return 36 end
  return hash(x, y, 31) < 0.1 and 34 or 33
end)

return { cart = "rust_street", rows = 28, sprites = placed }
