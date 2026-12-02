-- Pixel art for Ember Fist (CC BY 4.0). Five fighters (Rook, Lyra, Mako, Vela and the boss Volkar),
-- each 12 poses of 32x32 (2x2 cells) from cell f * 48: idle, idle 2, walk, crouch, jump, light,
-- heavy, special, block, hit, down, low kick. Pose k sits at cell f * 48 + (k // 4) * 16 + (k % 4) * 2.
-- Effects from cell 240: 240 spark, 241 fireball, 242 big spark, 243 dust, 244 ember fireball (boss).
-- The figures are drawn from a skeleton per pose, then outlined.
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- poses: head, neck, hip, front knee, front foot, back knee, back foot, front elbow, front hand,
-- back elbow, back hand (x, y in a 32x32 box, facing right, feet on y = 31)
local P = {
  { 15, 6, 15, 10, 14, 19, 18, 25, 20, 31, 11, 25, 9, 31, 19, 14, 22, 11, 14, 14, 18, 9 },
  { 15, 7, 15, 11, 14, 20, 18, 25, 20, 31, 11, 26, 9, 31, 19, 15, 22, 12, 14, 15, 18, 10 },
  { 16, 6, 16, 10, 15, 19, 20, 24, 22, 31, 12, 25, 8, 31, 20, 14, 23, 11, 15, 14, 19, 9 },
  { 16, 14, 16, 17, 14, 24, 20, 25, 21, 31, 9, 26, 8, 31, 20, 19, 22, 17, 15, 20, 19, 15 },
  { 16, 5, 16, 9, 15, 17, 20, 18, 17, 24, 11, 21, 9, 26, 20, 11, 21, 7, 12, 12, 11, 8 },
  { 15, 6, 15, 10, 14, 19, 18, 25, 20, 31, 11, 25, 9, 31, 23, 10, 29, 10, 14, 14, 17, 10 },
  { 12, 7, 13, 10, 14, 19, 23, 16, 30, 14, 12, 25, 10, 31, 16, 13, 18, 10, 10, 13, 13, 9 },
  { 16, 7, 16, 11, 14, 19, 18, 25, 21, 31, 10, 25, 7, 31, 22, 13, 28, 12, 21, 15, 27, 15 },
  { 13, 6, 14, 10, 13, 19, 17, 25, 19, 31, 10, 25, 8, 31, 18, 13, 21, 8, 17, 14, 20, 10 },
  { 11, 7, 12, 10, 14, 19, 17, 25, 19, 31, 11, 25, 9, 31, 10, 11, 8, 7, 16, 9, 18, 6 },
  { 4, 27, 8, 27, 17, 28, 23, 26, 29, 30, 22, 29, 28, 31, 7, 24, 6, 21, 11, 29, 13, 31 },
  { 15, 14, 15, 17, 14, 24, 22, 28, 30, 29, 9, 26, 8, 31, 20, 19, 22, 16, 14, 20, 18, 15 },
}

-- skin, skin shade, hair, top, top shade, legs, legs shade, belt, extra, arm width, leg width, body width
local LOOKS = {
  { skin = 43, shade = 42, hair = 40, top = 8, tshade = 24, legs = 33, lshade = 32, belt = 10, style = "bald", arm = 2.4, leg = 2.8, body = 5 },
  { skin = 15, shade = 31, hair = 48, top = 63, tshade = 62, legs = 39, lshade = 38, belt = 62, style = "tail", arm = 1.5, leg = 2, body = 3.2 },
  { skin = 42, shade = 41, hair = 33, top = 9, tshade = 25, legs = 9, lshade = 25, belt = 0, style = "spiky", arm = 1.8, leg = 2.4, body = 4 },
  { skin = 15, shade = 31, hair = 38, top = 61, tshade = 60, legs = 60, lshade = 18, belt = 58, style = "long", arm = 1.6, leg = 2.2, body = 3.6, staff = true },
  { skin = 54, shade = 53, hair = 39, top = 34, tshade = 33, legs = 33, lshade = 32, belt = 9, style = "horns", arm = 2.6, leg = 3, body = 5.4 },
}

local function blank()
  local g = {}
  for i = 0, 32 * 32 - 1 do g[i] = -1 end
  return g
end

local function put(g, x, y, c)
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  if x >= 0 and x < 32 and y >= 0 and y < 32 then g[y * 32 + x] = c end
end

local function disc(g, cx, cy, r, c)
  for y = math.floor(cy - r), math.ceil(cy + r) do
    for x = math.floor(cx - r), math.ceil(cx + r) do
      if (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r + 0.3 then put(g, x, y, c) end
    end
  end
end

local function limb(g, x0, y0, x1, y1, w, c)
  local n = math.max(1, math.ceil(math.max(math.abs(x1 - x0), math.abs(y1 - y0)) * 2))
  for i = 0, n do
    local t = i / n
    disc(g, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, w / 2, c)
  end
end

local function pose_sprite(look, k)
  local p = P[k + 1]
  local hx, hy, nx, ny, ix, iy = p[1], p[2], p[3], p[4], p[5], p[6]
  local g = blank()
  -- the far arm and leg first, in shade
  limb(g, ix, iy, p[11], p[12], look.leg, look.lshade)
  limb(g, p[11], p[12], p[13], p[14], look.leg * 0.9, look.lshade)
  limb(g, p[13] - 1, p[14], p[13] + 2, p[14], 2, 33)
  limb(g, nx, ny + 1, p[19], p[20], look.arm, look.shade)
  limb(g, p[19], p[20], p[21], p[22], look.arm * 0.9, look.shade)
  disc(g, p[21], p[22], look.arm * 0.7, look.shade)
  if look.staff then limb(g, p[21] - (p[17] - p[21]) * 0.6, p[22] - (p[18] - p[22]) * 0.6, p[17] + (p[17] - p[21]) * 0.9, p[18] + (p[18] - p[22]) * 0.9, 1.2, 41) end
  -- the body
  limb(g, nx, ny + 0.5, ix, iy, look.body + 0.8, look.top)
  limb(g, nx + 1, ny + 1, ix + 1, iy - 1, look.body * 0.35, look.tshade)
  limb(g, ix - look.body / 2, iy, ix + look.body / 2, iy, 1.5, look.belt)
  -- the near leg and arm
  limb(g, ix, iy, p[7], p[8], look.leg, look.legs)
  limb(g, p[7], p[8], p[9], p[10], look.leg * 0.9, look.legs)
  limb(g, p[9] - 1, p[10], p[9] + 2, p[10], 2, 33)
  limb(g, nx, ny + 1, p[15], p[16], look.arm, look.skin)
  limb(g, p[15], p[16], p[17], p[18], look.arm * 0.9, look.skin)
  disc(g, p[17], p[18], look.arm * 0.75, look.style == "horns" and 9 or 8)
  -- the head
  disc(g, hx, hy, 3.6, look.skin)
  local back = hx < nx and 1 or -1
  if k == 10 then back = 1 end
  put(g, hx - back * 2, hy - 0.5, 0)
  if look.style == "bald" then
    limb(g, hx - 1, hy + 2.5, hx + 2, hy + 2.5, 1.3, look.hair)
  elseif look.style == "tail" then
    limb(g, hx - 3, hy - 3, hx + 2, hy - 3, 1.6, look.hair)
    limb(g, hx + back * 3, hy - 2, hx + back * 7, hy + 3, 1.6, look.hair)
  elseif look.style == "spiky" then
    for i = -3, 2 do limb(g, hx + i, hy - 2, hx + i - back * 1.5, hy - 5 - (i % 2), 1, look.hair) end
    limb(g, hx - 3, hy - 1.5, hx + 3, hy - 1.5, 1, 8)
    put(g, hx + back * 4, hy - 1, 8)
  elseif look.style == "long" then
    limb(g, hx - 3, hy - 3, hx + 2, hy - 3, 1.8, look.hair)
    limb(g, hx + back * 2.5, hy - 2, hx + back * 3.5, hy + 6, 2, look.hair)
  elseif look.style == "horns" then
    limb(g, hx - 2, hy - 2, hx - 4, hy - 6, 1.3, look.hair)
    limb(g, hx + 2, hy - 2, hx + 4, hy - 6, 1.3, look.hair)
    put(g, hx - back * 2, hy - 0.5, 10)
  end
  -- outline every shape
  local out = blank()
  for y = 0, 31 do
    for x = 0, 31 do
      local c = g[y * 32 + x]
      out[y * 32 + x] = c
      if c < 0 then
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local xx, yy = x + d[1], y + d[2]
          if xx >= 0 and xx < 32 and yy >= 0 and yy < 32 and g[yy * 32 + xx] >= 0 then out[y * 32 + x] = 32 end
        end
      end
    end
  end
  return fn(function(x, y) return out[y * 32 + x] end, 2)
end

local sprites = {}
for f, look in ipairs(LOOKS) do
  for k = 0, 11 do sprites[(f - 1) * 48 + (k // 4) * 16 + (k % 4) * 2] = pose_sprite(look, k) end
end

sprites[240] = fn(function(x, y)
  local dx, dy = x - 7.5, y - 7.5
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 2 then return 7 end
  if (math.abs(dx) < 1 or math.abs(dy) < 1) and d < 7.5 then return d < 4 and 10 or 9 end
  if math.abs(math.abs(dx) - math.abs(dy)) < 1 and d < 5 then return 10 end
  return -1
end)
sprites[241] = fn(function(x, y)
  local d = math.sqrt(((x - 10) / 1.2) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 21) * 2
  if x < 10 then d = math.sqrt(((x - 10) / 2.6) ^ 2 + ((y - 7.5) * 1.3) ^ 2) + hash(x, y, 22) * 2.5 end
  if d < 2.5 then return 7 end
  if d < 4 then return 10 end
  if d < 5.5 then return 9 end
  if d < 6.5 then return 25 end
  return -1
end)
sprites[242] = fn(function(x, y)
  local dx, dy = x - 7.5, y - 7.5
  local d = math.sqrt(dx * dx + dy * dy)
  local a = math.atan(dy, dx)
  local spike = 4.5 + 3 * math.abs(math.cos(a * 4))
  if d < 2.5 then return 7 end
  if d < spike - 1.5 then return 10 end
  if d < spike then return 9 end
  return -1
end)
sprites[243] = fn(function(x, y)
  local d = ((x - 7.5) / 7) ^ 2 + ((y - 11) / 4) ^ 2 + hash(x, y, 23) * 0.5
  if d > 1 then return -1 end
  return d < 0.5 and 38 or 37
end)
sprites[244] = fn(function(x, y)
  local d = math.sqrt(((x - 10) / 1.2) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, 24) * 2
  if x < 10 then d = math.sqrt(((x - 10) / 2.6) ^ 2 + ((y - 7.5) * 1.3) ^ 2) + hash(x, y, 25) * 2.5 end
  if d < 2.5 then return 14 end
  if d < 4 then return 61 end
  if d < 5.5 then return 60 end
  if d < 6.5 then return 18 end
  return -1
end)

return { cart = "ember_fist", rows = 31, sprites = sprites }
