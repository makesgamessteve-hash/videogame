-- Pixel art for Blaze Barrage (CC BY 4.0).
-- 0-1 your ship; 2 your bolt; 3-4 enemy bullets; 5 power capsule; 6 bomb icon; 7 life icon;
-- 8-9 dart; 10-11 saucer; 12-13 gunship; 14-15 space rocks; 16-19 explosion;
-- 24, 27, 48 the three cores (3x3 cells each).
local lib = require("tools.art.lib")
local fn, text, hash = lib.fn, lib.text, lib.hash

local K = { ["."] = -1, k = 0, w = 7, g = 6, G = 37, d = 35, D = 33, b = 12, B = 50, c = 51, r = 8, R = 24,
            m = 53, o = 9, y = 10, Y = 58, p = 61, P = 14, v = 60, e = 11, E = 46, n = 45, s = 22, S = 41 }

-- Ships are symmetric: write the left half (8 letters) and mirror it.
local function mirror(rows)
  local out = {}
  for i, r in ipairs(rows) do out[i] = r .. r:reverse() end
  return out
end

local ship_top = {
  ".......w", "......wc", "......wc", ".....gwb", ".....gbB", "....gGbB", "..r.gGww", "..rgGGgw",
  ".rgGGgGg", "rgGGdgGg", "gGGd.gGG", "gGd..dGd", "Gd...ddd",
}
local function ship(flame)
  local rows = {}
  for i, r in ipairs(ship_top) do rows[i] = r end
  rows[14] = flame and "......oy" or ".......y"
  rows[15] = flame and ".......o" or ".......o"
  rows[16] = flame and ".......o" or "........"
  return text(mirror(rows), K)
end

local dart1 = text(mirror({
  "........", "..m.....", "..rm....", "..rrm...", "..rRrm..", "...rRrmm", "...rRRrr", "....rRRy",
  "....rRyw", ".....rRy", ".....rRR", "......rR", "......rr", ".......r", "........", "........",
}), K)
local dart2 = text(mirror({
  "........", "........", "..m.....", "..rm....", "..rrm...", "...rRrmm", "...rRRrr", "....rRRy",
  "....rRyw", ".....rRy", ".....rRR", "......rR", "......rr", ".......o", ".......y", "........",
}), K)

local function saucer(lit)
  return text(mirror({
    "........", "........", "........", "......vv", "....vppp", "..vppccc", ".vpppccw", "vpppPPPP",
    "vppPPPPP", ".vvv" .. (lit and "y" or "P") .. "ppp", "...v.vvv", "........", "........", "........",
    "........", "........",
  }), K)
end

local function gunship(lit)
  return text(mirror({
    "..nn....", ".nEEn...", ".nEen.nn", ".nEennEE", "..neEEEe", "..nEEeEE", ".nnEeeE" .. (lit and "y" or "e"),
    "nEEEeEyw", "nEeeeEEy", "nEEEEEEE", ".nnnEEEE", "...n.nnE", "......nn", "......n" .. (lit and "o" or "."),
    "........", "........",
  }), K)
end

-- Bolts and bullets.
local bolt = fn(function(x, y)
  if (x == 4 or x == 5 or x == 10 or x == 11) and y >= 2 and y <= 13 then
    if y <= 4 then return 7 end
    return (x == 4 or x == 11) and 10 or 23
  end
  return -1
end)
local function orb(r, outer, inner)
  return fn(function(x, y)
    local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2)
    if d < r * 0.45 then return 7 end
    if d < r * 0.75 then return inner end
    if d < r then return outer end
    return -1
  end)
end

local capsule = text({
  "................",
  "....SSSSSSSS....",
  "...SyyyyyyyyS...",
  "..SyYYYYYYYYyS..",
  "..SyYwwwwwYYyS..",
  "..SyYwYYYwwYyS..",
  "..SyYwYYYYwYyS..",
  "..SyYwYYYwwYyS..",
  "..SyYwwwwwYYyS..",
  "..SyYwYYYYYYyS..",
  "..SyYwYYYYYYyS..",
  "..SyYwYYYYYYyS..",
  "..SyYYYYYYYYyS..",
  "...SyyyyyyyyS...",
  "....SSSSSSSS....",
  "................",
}, K)

-- HUD icons live in the top-left 8x8 of their cell.
local bomb_icon = fn(function(x, y)
  if x > 7 or y > 7 then return -1 end
  if x == 5 and y <= 1 then return 9 end
  local d = math.sqrt((x - 3.5) ^ 2 + (y - 4.5) ^ 2)
  if d < 1.2 then return 7 end
  if d < 3.3 then return 8 end
  return -1
end)
local life_icon = fn(function(x, y)
  if x > 7 or y > 7 then return -1 end
  local w = math.abs(x - 3.5)
  if y == 7 then return w > 1.6 and w < 3.6 and 9 or -1 end
  if w < y * 0.5 + 0.5 then return (w < 1 and y < 4) and 51 or 6 end
  return -1
end)

local function rock(seed, r)
  return fn(function(x, y)
    local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x // 2, y // 2, seed) * 1.5
    if d > r then return -1 end
    if d > r - 1.5 then return 16 end
    if hash(x // 3, y // 3, seed + 1) < 0.25 then return 21 end
    return (x + y < 14) and 41 or 40
  end)
end

local function blast(stage)
  return fn(function(x, y)
    local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 60 + stage) * 1.6
    local r = 3 + stage * 1.6
    if d > r then return -1 end
    if stage == 3 then return d > r - 2.5 and 33 or 35 end
    local t = d / r
    if t < 0.35 - stage * 0.1 then return 7 end
    if t < 0.6 then return 10 end
    if t < 0.85 then return 9 end
    return stage >= 2 and 53 or 8
  end)
end

-- The cores: 48x48 war machines, mirrored around the middle.
local function core(body, dark, glow, eye, wing)
  return fn(function(x, y)
    local cx = math.abs(x - 23.5)
    local cy = y - 22
    local h = hash(math.floor(cx), y, 70)
    -- glowing heart
    local dh = math.sqrt(cx * cx + (cy - 2) ^ 2)
    if dh < 4 then return 7 end
    if dh < 6.5 then return eye end
    -- armoured body
    local body_r = 13 + (cy > 0 and -cy * 0.25 or cy * 0.1)
    local db = math.sqrt(cx * cx * 1.1 + cy * cy * 0.9)
    if db < body_r then
      if db > body_r - 2 then return dark end
      if (math.floor(cx) + y) % 7 == 0 then return dark end
      return h < 0.15 and glow or body
    end
    -- wings
    if wing == "blade" then
      if cx < 23 and cy > -14 + cx * 0.4 and cy < -6 + cx * 0.55 then
        return (cy > -8 + cx * 0.5) and glow or (h < 0.2 and dark or body)
      end
    elseif wing == "claw" then
      if cx > 10 and cx < 22 and cy > -4 and cy < 18 - (cx - 10) * 0.6 then
        if cy > 14 - (cx - 10) * 0.6 then return glow end
        return (math.floor(cy) % 4 == 0) and dark or body
      end
    else -- "ring"
      local dr = math.sqrt(cx * cx + cy * cy)
      if dr > 18 and dr < 23 then
        if math.floor(math.atan(cy, cx + 0.01) * 4) % 2 == 0 then return glow end
        return dark
      end
    end
    -- cannons
    if cx > 5 and cx < 8 and cy > 10 and cy < 21 then return cy > 18 and glow or dark end
    return -1
  end, 3)
end

return {
  cart = "blaze_barrage",
  rows = 9,
  sprites = {
    [0] = ship(true), [1] = ship(false), [2] = bolt, [3] = orb(3.5, 14, 8), [4] = orb(4.8, 28, 12),
    [5] = capsule, [6] = bomb_icon, [7] = life_icon,
    [8] = dart1, [9] = dart2, [10] = saucer(true), [11] = saucer(false), [12] = gunship(true), [13] = gunship(false),
    [14] = rock(80, 7.5), [15] = rock(81, 5),
    [16] = blast(0), [17] = blast(1), [18] = blast(2), [19] = blast(3),
    [24] = core(20, 52, 9, 10, "blade"),
    [27] = core(29, 60, 14, 63, "claw"),
    [48] = core(54, 52, 10, 25, "ring"),
  },
}
