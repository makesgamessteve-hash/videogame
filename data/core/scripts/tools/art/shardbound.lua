-- Pixel art for Shardbound (CC BY 4.0).
-- Row 0-1: overworld tiles (grass, forest, road, tree, mountain, water x2, bridge, sand, rocks, fire wall,
--          town, cave, temple, peak, spire). Row 2: town tiles. Row 3: dungeon wall/floor pairs.
-- Row 4: chest, open chest, stairs, shard, cursor. Row 5-6: walking party and townsfolk.
-- Row 7: the party in battle (warrior, mage, healer: stand + act) and a fallen one.
-- Row 8-10: monsters 0..17, then effects (slash, fire, ice, bolt, light, poison).
-- Row 11-12: the four guardians (32x32). Row 13-14: the Dawn Crystal (32x32).
local lib = require("tools.art.lib")
local fn, hash = lib.fn, lib.hash

-- ---------------------------------------------------------------- a small canvas
local function grid(n)
  local g = { n = n }
  for y = 0, n - 1 do g[y] = {} end
  return g
end

local function put(g, x, y, c)
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  if x >= 0 and y >= 0 and x < g.n and y < g.n then g[y][x] = c end
end

local function box(g, x0, y0, x1, y1, c)
  for y = y0, y1 do for x = x0, x1 do put(g, x, y, c) end end
end

local function oval(g, cx, cy, rx, ry, c, shade)
  for y = math.floor(cy - ry), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx) do
      local d = ((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2
      if d <= 1 then put(g, x, y, (shade and (x - cx) + (y - cy) > (rx + ry) * 0.35) and shade or c) end
    end
  end
end

-- a dark rim around everything drawn so far
local function outline(g, c)
  local add = {}
  for y = 0, g.n - 1 do
    for x = 0, g.n - 1 do
      if g[y][x] == nil then
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local r = g[y + d[2]]
          if r and r[x + d[1]] ~= nil and r[x + d[1]] ~= c then add[#add + 1] = { x, y } break end
        end
      end
    end
  end
  for _, p in ipairs(add) do g[p[2]][p[1]] = c end
  return g
end

local function sprite(g)
  return fn(function(x, y) return g[y][x] or -1 end, g.n // 16)
end

-- ---------------------------------------------------------------- tiles
local function noise(a, b, seed, p) return fn(function(x, y) return hash(x, y, seed) < p and b or a end) end

local grass = fn(function(x, y)
  local h = hash(x, y, 1)
  if h < 0.06 then return 47 end
  if h < 0.14 and y % 4 == 1 then return 27 end
  return 46
end)
local forest = fn(function(x, y)
  local cx, cy = (x // 8) * 8 + 4, (y // 8) * 8 + 3
  local d = (x - cx) ^ 2 + (y - cy) ^ 2
  if d < 10 then return (x + y) % 3 == 0 and 46 or 45 end
  if math.abs(x - cx) < 1 and y > cy and y <= cy + 4 then return 41 end
  return 46
end)
local road = fn(function(x, y) local h = hash(x, y, 3); return h < 0.1 and 42 or h < 0.2 and 40 or 43 end)
local tree = fn(function(x, y)
  local d = ((x - 7.5) / 7) ^ 2 + ((y - 6) / 6) ^ 2
  if d <= 1 then return (x - 7.5 + y - 6 > 4) and 44 or (hash(x, y, 4) < 0.2 and 46 or 45) end
  if y >= 11 and x >= 6 and x <= 9 then return x == 6 and 40 or 41 end
  return 46
end)
local mountain = fn(function(x, y)
  local h = 15 - y
  local half = (15 - h) * 0.55 + 1
  if math.abs(x - 7.5) <= half and y >= 1 then
    if y <= 4 then return 7 end
    return x < 7.5 and 37 or 36
  end
  return 46
end)
local function water(phase)
  return fn(function(x, y)
    if (y + phase * 2) % 8 == 2 and (x + y * 3 + phase * 4) % 8 < 3 then return 51 end
    return 50
  end)
end
local bridge = fn(function(x, y)
  if y <= 1 or y >= 14 then return 40 end
  return x % 4 == 0 and 41 or 42
end)
local sand = noise(43, 42, 6, 0.15)
local rocks = fn(function(x, y)
  for _, r in ipairs({ { 4, 10, 4 }, { 11, 9, 4 }, { 8, 4, 4 } }) do
    if (x - r[1]) ^ 2 + (y - r[2]) ^ 2 <= r[3] ^ 2 then return (x + y) % 5 == 0 and 35 or 37 end
  end
  return 43
end)
local firewall = fn(function(x, y)
  local h = 14 - math.floor(6 * math.abs(math.sin(x * 0.9)) + hash(x, 0, 7) * 4)
  if y < 16 - h then return 43 end
  local t = (y - (16 - h)) / h
  return t < 0.25 and 10 or t < 0.6 and 9 or 25
end)
-- overworld places drawn on grass
local function place(f)
  return fn(function(x, y)
    local c = f(x, y)
    if c and c >= 0 then return c end
    return grass.at(x, y)
  end)
end
local town = place(function(x, y)
  if y >= 3 and y <= 6 and math.abs(x - 7.5) <= y - 1 then return 8 end
  if y >= 7 and y <= 13 and x >= 2 and x <= 13 then
    if y >= 10 and x >= 6 and x <= 9 then return 16 end
    if y == 8 and (x == 4 or x == 11) then return 10 end
    return 15
  end
  return -1
end)
local cave = place(function(x, y)
  local d = ((x - 7.5) / 7.5) ^ 2 + ((y - 15) / 12) ^ 2
  if d <= 1 then
    local e = ((x - 7.5) / 4) ^ 2 + ((y - 15) / 7) ^ 2
    if e <= 1 then return 0 end
    return hash(x, y, 8) < 0.3 and 35 or 36
  end
  return -1
end)
local temple = fn(function(x, y)
  if y >= 13 then return 50 end
  if y >= 3 and x >= 2 and x <= 13 then
    if y == 3 then return 39 end
    if x % 3 == 2 and y < 12 then return 7 end
    if y >= 9 and x >= 6 and x <= 9 then return 17 end
    return 38
  end
  if y < 3 and math.abs(x - 7.5) <= y * 2 + 1 then return 39 end
  return 50
end)
local peak = place(function(x, y)
  local half = y * 0.5 + 0.5
  if math.abs(x - 7.5) <= half then
    if y <= 2 then return y == 0 and 10 or 9 end
    return x < 7.5 and 20 or 41
  end
  return -1
end)
local spire = place(function(x, y)
  local half = y < 4 and 1 or 2 + (y - 4) // 4
  if math.abs(x - 7.5) <= half then
    if y >= 1 and y <= 3 then return 61 end
    if y > 11 and math.abs(x - 7.5) < 1 then return 0 end
    return x < 7.5 and 60 or 18
  end
  return -1
end)

local cobble = fn(function(x, y)
  if (x % 8 == 0) or ((y % 8 == 0) and true) then return 37 end
  return hash(x // 8, y // 8, 9) < 0.5 and 38 or 39
end)
local roof = fn(function(x, y)
  if y % 4 == 3 then return 53 end
  return (x + (y // 4) * 2) % 8 == 0 and 53 or 54
end)
local wall = fn(function(x, y)
  if y % 5 == 4 then return 42 end
  if (x + (y // 5) * 4) % 8 == 0 then return 42 end
  return 43
end)
local function door(sign)
  return fn(function(x, y)
    if x >= 4 and x <= 11 and y >= 6 then
      if x == 4 or x == 11 or y == 6 then return 40 end
      return y == 11 and x == 9 and 10 or 41
    end
    if y >= 0 and y <= 4 and x >= 2 and x <= 13 then
      if y == 0 or y == 4 or x == 2 or x == 13 then return 40 end
      return sign(x, y) and 10 or 41
    end
    return wall.at(x, y)
  end)
end
local inn = door(function(x, y) return (x == 5 or x == 9) and y >= 1 and y <= 3 or (y == 2 and x >= 5 and x <= 9) and x ~= 7 end)
local arms = door(function(x, y) return x - 4 == y or 10 - x == y end)
local items = door(function(x, y) return (x - 7.5) ^ 2 + (y - 2) ^ 2 <= 2.5 end)
local flowers = fn(function(x, y)
  local h = hash(x // 3, y // 3, 10)
  if (x % 3 == 1) and (y % 3 == 1) and h < 0.5 then return h < 0.25 and 14 or 10 end
  return cobble.at(x, y)
end)
local well = fn(function(x, y)
  local d = (x - 7.5) ^ 2 + (y - 8) ^ 2
  if d <= 12 then return 50 end
  if d <= 36 then return (x + y) % 2 == 0 and 36 or 37 end
  return cobble.at(x, y)
end)

local function dungeon_wall(a, b, c)
  return fn(function(x, y)
    if y >= 13 then return c end
    if y % 6 == 5 or (x + (y // 6) * 5) % 10 == 0 then return c end
    return hash(x, y, 11) < 0.15 and b or a
  end)
end
local function dungeon_floor(a, b)
  return fn(function(x, y) return hash(x, y, 12) < 0.12 and b or a end)
end

-- ---------------------------------------------------------------- things
local function chest(open)
  return fn(function(x, y)
    if x < 2 or x > 13 or y < 4 or y > 14 then return -1 end
    if open and y < 8 then return y == 7 and 41 or 16 end
    if x == 2 or x == 13 or y == 4 or y == 14 then return 16 end
    if y == 8 then return 58 end
    if x >= 7 and x <= 8 and y >= 8 and y <= 10 then return 10 end
    return y < 8 and 42 or 41
  end)
end
local stairs = fn(function(x, y)
  local step = y // 3
  if x >= step and x <= 15 - step then return step % 2 == 0 and 38 or 36 end
  return 33
end)
local shard = fn(function(x, y)
  local half = y < 8 and y * 0.7 or (15 - y) * 0.7
  if math.abs(x - 7.5) <= half and y >= 1 and y <= 14 then
    if x - 7.5 < -half + 1.5 then return 7 end
    return x < 7.5 and 51 or 50
  end
  return -1
end)
local cursor = fn(function(x, y)
  if y >= 4 and y <= 12 and x >= 3 and x - 3 <= 4 - math.abs(y - 8) then return x == 3 and 9 or 10 end
  return -1
end)

-- ---------------------------------------------------------------- people (16x16)
-- look: skin, hair, top, bottom, extra (hat or hood colour); pose: down1, down2, up1, up2, side1, side2,
-- stand (battle, facing left), act (battle: arm forward), ko
local function person(look, pose)
  local g = grid(16)
  local up, side = pose:match("^up"), pose:match("^side") or pose == "stand" or pose == "act"
  local step = pose:match("2$") and 1 or 0
  -- legs
  if pose == "ko" then
    box(g, 2, 11, 13, 13, look.top)
    box(g, 12, 10, 14, 13, look.skin)
    box(g, 13, 9, 15, 10, look.hair)
    box(g, 1, 12, 3, 13, look.bottom)
    return sprite(outline(g, 0))
  end
  if step == 0 then
    box(g, 5, 12, 6, 14, look.bottom); box(g, 9, 12, 10, 14, look.bottom)
  else
    box(g, 5, 12, 6, 13, look.bottom); box(g, 9, 12, 10, 14, look.bottom); box(g, 5, 14, 6, 14, 0)
  end
  box(g, 4, 15, 6, 15, 40); box(g, 9, 15, 11, 15, 40)
  -- body
  box(g, 4, 8, 11, 12, look.top)
  if look.cape then box(g, side and 10 or 4, 8, side and 12 or 11, 13, look.cape) end
  if look.belt then box(g, 4, 11, 11, 11, look.belt) end
  -- arms
  if pose == "act" then
    box(g, 0, 8, 4, 9, look.top); put(g, 0, 8, look.skin)
  else
    box(g, 3, 8, 3, 11, look.top); box(g, 12, 8, 12, 11, look.top)
    put(g, 3, 12, look.skin); put(g, 12, 12, look.skin)
  end
  -- head
  box(g, 4, 2, 11, 7, look.skin)
  box(g, 4, 1, 11, 2, look.hair)
  if up then
    box(g, 4, 2, 11, 6, look.hair)
  elseif side then
    box(g, 7, 2, 11, 4, look.hair); box(g, 10, 3, 11, 6, look.hair)
    put(g, 5, 4, 0)
  else
    box(g, 4, 2, 4, 5, look.hair); box(g, 11, 2, 11, 5, look.hair)
    put(g, 6, 4, 0); put(g, 9, 4, 0)
  end
  if look.hat then box(g, 3, 0, 12, 1, look.hat); box(g, 6, -1, 9, 0, look.hat) end
  if look.band then box(g, 4, 2, 11, 2, look.band) end
  -- what they carry
  if look.weapon == "sword" and (pose == "stand" or pose == "act") then
    if pose == "act" then box(g, 0, 4, 0, 7, 39) else box(g, 2, 5, 2, 10, 39); put(g, 2, 11, 40) end
  elseif look.weapon == "staff" and (pose == "stand" or pose == "act") then
    local sx = pose == "act" and 1 or 2
    box(g, sx, 3, sx, 13, 41); put(g, sx, 2, pose == "act" and 10 or 14); put(g, sx, 1, pose == "act" and 9 or 14)
  elseif look.weapon == "mace" and (pose == "stand" or pose == "act") then
    local sx = pose == "act" and 1 or 2
    box(g, sx, 6, sx, 12, 41); box(g, sx - 1, 4, sx + 1, 6, 38)
  end
  return sprite(outline(g, 0))
end

local WARRIOR = { skin = 15, hair = 20, top = 54, bottom = 41, belt = 40, band = 8, weapon = "sword", cape = nil }
local MAGE = { skin = 15, hair = 13, top = 61, bottom = 60, hat = 60, weapon = "staff" }
local HEALER = { skin = 43, hair = 10, top = 7, bottom = 38, belt = 12, weapon = "mace", cape = 51 }
local ELDER = { skin = 15, hair = 6, top = 29, bottom = 21, band = 6 }
local WOMAN = { skin = 15, hair = 4, top = 14, bottom = 2, belt = 7 }
local KID = { skin = 43, hair = 41, top = 26, bottom = 49 }
local GUARD = { skin = 15, hair = 35, top = 37, bottom = 34, hat = 36, belt = 40 }
local SAILOR = { skin = 31, hair = 23, top = 7, bottom = 28, hat = 28 }
local HARBOR = { skin = 15, hair = 33, top = 49, bottom = 17, hat = 17, belt = 58 }

-- ---------------------------------------------------------------- monsters (16x16, drawn twice as big)
local function blob(body, dark, eye, cap)
  local g = grid(16)
  oval(g, 7.5, 10.5, 6.5, 4.5, body, dark)
  if cap then oval(g, 7.5, 5, 7, 3.5, cap, dark); box(g, 5, 6, 10, 8, body) end
  put(g, 5, 10, eye); put(g, 10, 10, eye); put(g, 5, 9, 7); put(g, 10, 9, 7)
  if cap then put(g, 4, 4, 7); put(g, 10, 3, 7); put(g, 7, 5, 7) end
  return sprite(outline(g, 0))
end

local function beast(body, dark, eye, tail, horns)
  local g = grid(16)
  oval(g, 8, 9, 5.5, 3.5, body, dark)
  oval(g, 3.5, 7.5, 3, 2.5, body)
  box(g, 5, 11, 6, 14, dark); box(g, 10, 11, 11, 14, dark)
  put(g, 2, 7, eye); put(g, 0, 8, 0)
  put(g, 3, 5, body); put(g, 4, 4, body)
  if horns then put(g, 2, 4, horns); put(g, 4, 3, horns) end
  if tail then for i = 0, 3 do put(g, 13 + i * 0.7, 8 - i, tail) end end
  return sprite(outline(g, 0))
end

local function flyer(body, wing, eye, spots)
  local g = grid(16)
  for i = 0, 6 do
    oval(g, 3.5 - i * 0.2, 6 + i * 0.3, 3.5, 4.5 - i * 0.4, wing)
    oval(g, 11.5 + i * 0.2, 6 + i * 0.3, 3.5, 4.5 - i * 0.4, wing)
  end
  if spots then put(g, 3, 5, spots); put(g, 12, 5, spots); put(g, 2, 8, spots); put(g, 13, 8, spots) end
  oval(g, 7.5, 8, 2.2, 4.5, body)
  put(g, 6.5, 6, eye); put(g, 8.5, 6, eye)
  return sprite(outline(g, 0))
end

local function crab(body, dark, claw)
  local g = grid(16)
  oval(g, 7.5, 10, 6, 3.5, body, dark)
  oval(g, 2, 5, 2, 2, claw); oval(g, 13, 5, 2, 2, claw)
  box(g, 2, 7, 2, 8, dark); box(g, 13, 7, 13, 8, dark)
  for i = 0, 2 do put(g, 3 + i * 2, 14, dark); put(g, 12 - i * 2, 14, dark) end
  put(g, 6, 7, 0); put(g, 9, 7, 0); put(g, 6, 6, 7); put(g, 9, 6, 7)
  return sprite(outline(g, 0))
end

local function knight(armour, dark, eye, plume)
  local g = grid(16)
  box(g, 5, 2, 10, 7, armour); box(g, 6, 4, 9, 4, 0); put(g, 7, 4, eye); put(g, 8, 4, eye)
  if plume then box(g, 7, 0, 8, 1, plume) end
  box(g, 4, 8, 11, 12, armour); box(g, 4, 10, 11, 10, dark)
  box(g, 5, 13, 6, 15, dark); box(g, 9, 13, 10, 15, dark)
  box(g, 1, 6, 2, 14, 39); put(g, 1, 5, 39) -- blade
  box(g, 12, 8, 14, 12, dark)               -- shield
  return sprite(outline(g, 0))
end

local function serpent(body, belly, eye)
  local g = grid(16)
  for i = 0, 20 do
    local t = i / 20
    local x, y = 2 + t * 11, 13 - math.sin(t * math.pi * 1.5) * 4 - t * 4
    oval(g, x, y, 1.8, 1.8, i % 4 == 0 and belly or body)
  end
  oval(g, 13, 3.5, 2.5, 2, body)
  put(g, 14, 3, eye); put(g, 15, 4, 8)
  return sprite(outline(g, 0))
end

local function imp(body, dark, eye, wing)
  local g = grid(16)
  if wing then oval(g, 3, 6, 3, 3, wing); oval(g, 12, 6, 3, 3, wing) end
  oval(g, 7.5, 6, 3.5, 3.5, body)
  put(g, 4, 2, dark); put(g, 11, 2, dark); put(g, 4, 1, dark); put(g, 11, 1, dark)
  box(g, 5, 9, 10, 12, body); box(g, 5, 13, 6, 15, dark); box(g, 9, 13, 10, 15, dark)
  put(g, 6, 6, eye); put(g, 9, 6, eye)
  return sprite(outline(g, 0))
end

local function golem(body, dark, glow)
  local g = grid(16)
  box(g, 3, 6, 12, 12, body); box(g, 5, 2, 10, 6, body)
  box(g, 0, 6, 2, 12, dark); box(g, 13, 6, 15, 12, dark)
  box(g, 4, 13, 6, 15, dark); box(g, 9, 13, 11, 15, dark)
  put(g, 6, 4, glow); put(g, 9, 4, glow); box(g, 6, 8, 9, 9, glow)
  put(g, 4, 7, dark); put(g, 11, 10, dark); put(g, 8, 11, dark)
  return sprite(outline(g, 0))
end

local function eye(white, iris, lid)
  local g = grid(16)
  for i = 0, 5 do put(g, 2 + i * 2, 14 - (i % 2), lid); put(g, 2 + i * 2, 15 - (i % 2), lid) end
  oval(g, 7.5, 7.5, 6, 6, lid)
  oval(g, 7.5, 7.5, 4.5, 4, white)
  oval(g, 7.5, 7.5, 2.2, 2.2, iris); put(g, 7.5, 7.5, 0); put(g, 6, 6, 7)
  return sprite(outline(g, 0))
end

local function ghost(body, dark, eyec)
  local g = grid(16)
  oval(g, 7.5, 6.5, 5, 5, body, dark)
  box(g, 3, 7, 12, 12, body)
  for x = 3, 12 do if (x + 1) % 3 ~= 0 then put(g, x, 13, body) end end
  box(g, 5, 5, 6, 7, eyec); box(g, 9, 5, 10, 7, eyec)
  return sprite(outline(g, 0))
end

local function wisp(core, flame, eyec)
  local g = grid(16)
  oval(g, 7.5, 9, 5, 5, flame)
  for i = 0, 3 do box(g, 4 + i * 2, 2 + i % 2 * 2, 4 + i * 2, 6, flame) end
  oval(g, 7.5, 9.5, 3, 3, core)
  put(g, 6, 9, eyec); put(g, 9, 9, eyec)
  return sprite(outline(g, 0))
end

local function cap(stem, top, dark)
  local g = grid(16)
  oval(g, 7.5, 6, 7, 4.5, top, dark)
  box(g, 5, 9, 10, 14, stem)
  put(g, 6, 11, 0); put(g, 9, 11, 0); box(g, 7, 13, 8, 13, 0)
  for _, p in ipairs({ { 4, 4 }, { 9, 3 }, { 11, 6 }, { 6, 6 } }) do put(g, p[1], p[2], 7) end
  return sprite(outline(g, 0))
end

-- ---------------------------------------------------------------- guardians (32x32)
local function mossback()
  local g = grid(32)
  oval(g, 15.5, 18, 14, 10, 45, 44)
  for i = 0, 8 do oval(g, 6 + i * 2.6, 11 + (i % 3), 2.5, 2.5, 47) end
  for i = 0, 5 do put(g, 8 + i * 3, 9 + (i % 2), 26) end
  oval(g, 4, 23, 4, 3.5, 22)
  box(g, 6, 26, 9, 31, 41); box(g, 22, 26, 25, 31, 41)
  put(g, 2, 22, 8); put(g, 3, 22, 8); put(g, 1, 24, 0)
  return sprite(outline(g, 0))
end

local function tidecaller()
  local g = grid(32)
  for i = 0, 30 do
    local t = i / 30
    oval(g, 6 + t * 20, 28 - math.sin(t * math.pi) * 5, 3, 2.5, i % 5 == 0 and 63 or 62)
  end
  box(g, 11, 12, 20, 24, 63); box(g, 11, 20, 20, 21, 62)
  oval(g, 15.5, 8, 5, 5.5, 31)
  for y = 2, 22 do put(g, 9 + (y % 3 == 0 and 1 or 0), y, 12); put(g, 22 - (y % 3 == 0 and 1 or 0), y, 12) end
  box(g, 10, 2, 21, 4, 12)
  put(g, 13, 8, 0); put(g, 18, 8, 0); box(g, 14, 11, 17, 11, 2)
  box(g, 5, 12, 10, 13, 31); box(g, 21, 12, 26, 13, 31)
  box(g, 26, 4, 27, 20, 39); oval(g, 26.5, 4, 2, 2, 51)
  return sprite(outline(g, 0))
end

local function wyrm()
  local g = grid(32)
  for i = 0, 8 do oval(g, 4 + i * 2, 4 + i * 1.6, 7 - i * 0.5, 5, 18) end -- wing
  oval(g, 18, 20, 10, 7, 53, 52)
  for i = 0, 20 do local t = i / 20; oval(g, 26 - t * 4, 18 - t * 12, 3, 3, 53) end
  oval(g, 21, 5, 5, 3.5, 54)
  put(g, 22, 4, 10); put(g, 23, 4, 10); box(g, 24, 7, 26, 7, 9)
  for i = 0, 5 do put(g, 12 + i * 3, 14 - (i % 2), 25) end
  box(g, 12, 26, 15, 31, 52); box(g, 21, 26, 24, 31, 52)
  for i = 0, 6 do put(g, 3 + i, 22 + (i % 2), 9); put(g, 2 + i, 24, 25) end -- tail fire
  return sprite(outline(g, 0))
end

local function king()
  local g = grid(32)
  box(g, 8, 12, 23, 30, 60)
  for y = 12, 30 do if y % 3 == 0 then put(g, 8 + (y % 2), y, 61); put(g, 23 - (y % 2), y, 61) end end
  box(g, 2, 12, 7, 26, 60); box(g, 24, 12, 29, 26, 60)
  oval(g, 15.5, 7, 5, 5.5, 33)
  box(g, 12, 6, 14, 7, 63); box(g, 17, 6, 19, 7, 63)
  for i = 0, 4 do box(g, 9 + i * 3, 0, 10 + i * 3, 3 - (i % 2) * 2, 58) end
  box(g, 9, 2, 22, 3, 58)
  box(g, 13, 14, 18, 22, 18); oval(g, 15.5, 17, 2, 2, 63)
  box(g, 27, 6, 28, 30, 35); oval(g, 27.5, 5, 2.5, 2.5, 61)
  return sprite(outline(g, 0))
end

local crystal = fn(function(x, y)
  local half = y < 12 and y * 0.9 or (31 - y) * 0.6
  if y < 1 or y > 30 then return -1 end
  local dx = x - 15.5
  if math.abs(dx) > half then
    if hash(x, y, 13) < 0.04 then return 51 end
    return -1
  end
  if dx < -half + 2.5 then return 7 end
  if math.abs(dx) < 1 and y > 3 and y < 26 then return 51 end
  return dx < 0 and 51 or (y < 12 and 50 or 12)
end, 2)

-- ---------------------------------------------------------------- effects
local slash = fn(function(x, y)
  local d = math.abs((x - y))
  if d <= 1 and x > 1 and x < 15 then return d == 0 and 7 or 6 end
  if math.abs(x - y - 4) == 0 and x > 5 and x < 15 then return 39 end
  return -1
end)
local function burst(a, b, c, seed)
  return fn(function(x, y)
    local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2) + hash(x, y, seed) * 3
    if d < 3 then return a end
    if d < 5.5 then return b end
    if d < 7.5 then return hash(x, y, seed + 1) < 0.5 and c or -1 end
    return -1
  end)
end
local bolt = fn(function(x, y)
  local cx = 8 + ((y // 3) % 2 == 0 and -2 or 2) * ((y % 3) / 3)
  local zig = 8 + (y < 5 and (y - 2) or y < 10 and (7 - y) or (y - 12))
  if math.abs(x - zig) <= 1 then return math.abs(x - zig) < 0.5 and 7 or 10 end
  if math.abs(x - cx) < 0.5 and hash(x, y, 14) < 0.3 then return 23 end
  return -1
end)
local light = fn(function(x, y)
  if (x == 7 or x == 8) and y >= 1 and y <= 14 then return 7 end
  if (y == 7 or y == 8) and x >= 1 and x <= 14 then return 7 end
  if math.abs(x - 7.5) == math.abs(y - 7.5) and math.abs(x - 7.5) < 5 then return 23 end
  if hash(x, y, 15) < 0.05 then return 10 end
  return -1
end)
local bubbles = fn(function(x, y)
  for _, b in ipairs({ { 5, 10, 3 }, { 10, 6, 2.5 }, { 11, 12, 2 }, { 4, 4, 1.5 } }) do
    local d = (x - b[1]) ^ 2 + (y - b[2]) ^ 2
    if d <= b[3] ^ 2 then return d <= (b[3] - 1) ^ 2 and 61 or 13 end
  end
  return -1
end)

local sprites = {
  [0] = grass, forest, road, tree, mountain, water(0), water(1), bridge,
  sand, rocks, firewall, town, cave, temple, peak, spire,
  cobble, roof, wall, inn, arms, items, flowers, well,
  dungeon_wall(34, 35, 33), dungeon_floor(41, 40), dungeon_wall(19, 62, 17), dungeon_floor(62, 19),
  dungeon_wall(52, 53, 18), dungeon_floor(41, 20), dungeon_wall(60, 18, 17), dungeon_floor(21, 60),
  chest(false), chest(true), stairs, shard, cursor,
}
local function people(at, look, poses)
  for i, p in ipairs(poses) do sprites[at + i - 1] = person(look, p) end
end
people(40, WARRIOR, { "down1", "down2", "up1", "up2", "side1", "side2" })
people(46, MAGE, { "down1", "down2" })
people(48, HEALER, { "down1", "down2" })
sprites[50] = person(ELDER, "down1")
sprites[51] = person(WOMAN, "down1")
sprites[52] = person(KID, "down1")
sprites[53] = person(GUARD, "down1")
sprites[54] = person(SAILOR, "down1")
sprites[55] = person(HARBOR, "down1")
people(56, WARRIOR, { "stand", "act" })
people(58, MAGE, { "stand", "act" })
people(60, HEALER, { "stand", "act" })
sprites[62] = person(WARRIOR, "ko")

local monsters = {
  blob(11, 27, 0),                 -- gloop
  beast(36, 35, 8, 31),            -- thorn rat
  flyer(42, 22, 8, 41),            -- dust moth
  flyer(29, 21, 10),               -- cave bat
  cap(15, 2, 18),                  -- spore cap
  blob(41, 40, 10),                -- mud crawler
  blob(46, 45, 10, nil),           -- marsh toad
  wisp(23, 9, 0),                  -- sand wisp
  beast(27, 3, 10, 27, 26),        -- reed stalker
  crab(30, 24, 31),                -- coral crab
  knight(62, 19, 63, 63),          -- drowned knight
  serpent(13, 51, 10),             -- siren eel
  imp(54, 52, 10, 25),             -- ember imp
  golem(36, 35, 25),               -- rock golem
  beast(34, 33, 9, 25, 54),        -- ash hound
  knight(60, 17, 8, 61),           -- shade knight
  eye(7, 61, 60),                  -- void eye
  ghost(51, 50, 0),                -- frost wraith
}
for i, m in ipairs(monsters) do sprites[(i <= 16 and 63 or 63) + i] = m end
sprites[82], sprites[83], sprites[84] = slash, burst(10, 9, 8, 16), burst(7, 51, 50, 17)
sprites[85], sprites[86], sprites[87] = bolt, light, bubbles
sprites[88], sprites[90], sprites[92], sprites[94] = mossback(), tidecaller(), wyrm(), king()
sprites[104] = crystal

return { cart = "shardbound", rows = 15, sprites = sprites }
