-- Procedural voxel models for the sample library (MagicaVoxel .vox, z is up).
local noise = require("lib.noise")
local vox = {}

function vox.file(sx, sy, sz, frames, palette)
  local function chunk(id, content, children)
    children = children or ""
    return id .. string.pack("<I4I4", #content, #children) .. content .. children
  end
  local body = {}
  for _, voxels in ipairs(frames) do
    body[#body + 1] = chunk("SIZE", string.pack("<I4I4I4", sx, sy, sz))
    local xyzi = { string.pack("<I4", #voxels) }
    for _, v in ipairs(voxels) do xyzi[#xyzi + 1] = string.pack("BBBB", v[1], v[2], v[3], v[4]) end
    body[#body + 1] = chunk("XYZI", table.concat(xyzi))
  end
  local pal = {}
  for i = 1, 256 do
    local c = palette[i] or { 0, 0, 0 }
    pal[#pal + 1] = string.pack("BBBB", c[1], c[2], c[3], 255)
  end
  body[#body + 1] = chunk("RGBA", table.concat(pal))
  return "VOX " .. string.pack("<I4", 150) .. chunk("MAIN", "", table.concat(body))
end

-- A model under construction: a sparse grid with drawing helpers.
local function model(n)
  local m = { n = n, cells = {} }
  function m.set(x, y, z, c)
    if x >= 0 and y >= 0 and z >= 0 and x < n and y < n and z < n then m.cells[x + n * (y + n * z)] = c end
  end
  function m.box(x0, y0, z0, x1, y1, z1, c)
    for z = z0, z1 do for y = y0, y1 do for x = x0, x1 do m.set(x, y, z, c) end end end
  end
  function m.ball(cx, cy, cz, r, c, rnd)
    for z = cz - r, cz + r do for y = cy - r, cy + r do for x = cx - r, cx + r do
      local d = (x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2
      if d <= r * r + (rnd and rnd() * r or 0) then m.set(x, y, z, c) end
    end end end
  end
  function m.cyl(cx, cy, z0, z1, r, c)
    for z = z0, z1 do for y = cy - r, cy + r do for x = cx - r, cx + r do
      if (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r + r * 0.5 then m.set(x, y, z, c) end
    end end end
  end
  function m.list()
    local out = {}
    for i = 0, n * n * n - 1 do
      local c = m.cells[i]
      if c then out[#out + 1] = { i % n, (i // n) % n, i // (n * n), c } end
    end
    return out
  end
  return m
end

-- Shared palette: 1 bark, 2 leaf, 3 dark leaf, 4 stone, 5 dark stone, 6 wood, 7 dark wood, 8 gold,
-- 9 red, 10 white, 11 cap red, 12 crystal, 13 crystal light, 14 roof, 15 wall, 16 snow, 17 cactus,
-- 18 flame, 19 flame core, 20 slime, 21 metal, 22 blue, 23 pink, 24 black
vox.palette = { { 110, 72, 44 }, { 80, 170, 70 }, { 50, 120, 50 }, { 150, 150, 160 }, { 100, 100, 110 },
  { 180, 130, 80 }, { 120, 80, 50 }, { 250, 200, 60 }, { 220, 50, 60 }, { 240, 240, 240 }, { 230, 60, 60 },
  { 120, 200, 255 }, { 200, 240, 255 }, { 170, 60, 50 }, { 230, 220, 190 }, { 250, 250, 255 }, { 70, 160, 80 },
  { 255, 140, 40 }, { 255, 230, 120 }, { 120, 220, 90 }, { 170, 175, 185 }, { 60, 110, 220 }, { 250, 140, 190 },
  { 20, 20, 25 } }

local builders = {}
function builders.tree(m, r) m.cyl(7, 7, 0, 6, 1, 1); m.ball(7, 7, 10, 5, 2, r); m.ball(5, 8, 9, 2, 3) end
function builders.pine(m) m.cyl(7, 7, 0, 3, 1, 1); for z = 3, 14 do m.cyl(7, 7, z, z, math.max(0, (14 - z) // 2), 3) end end
function builders.bush(m, r) m.ball(7, 7, 3, 4, 2, r); m.ball(5, 6, 5, 2, 3) end
function builders.rock(m, r) m.ball(7, 7, 2, 4, 4, r); m.ball(8, 6, 4, 2, 5) end
function builders.boulder(m, r) m.ball(7, 7, 5, 6, 5, r) end
function builders.crate(m) m.box(2, 2, 0, 12, 12, 10, 6); m.box(2, 2, 0, 12, 3, 10, 7); m.box(2, 11, 0, 12, 12, 10, 7) end
function builders.chest(m) m.box(2, 4, 0, 12, 10, 6, 6); m.box(2, 4, 7, 12, 10, 9, 7); m.box(6, 3, 4, 8, 3, 7, 8) end
function builders.barrel(m) m.cyl(7, 7, 0, 11, 5, 6); m.cyl(7, 7, 2, 2, 5, 21); m.cyl(7, 7, 9, 9, 5, 21) end
function builders.mushroom(m) m.cyl(7, 7, 0, 5, 1, 15); m.ball(7, 7, 7, 5, 11); m.box(2, 2, 0, 12, 12, 5, nil)
  for _, p in ipairs({ { 5, 5 }, { 9, 8 }, { 6, 10 } }) do m.set(p[1], p[2], 11, 10) end end
function builders.crystal(m) for z = 0, 13 do m.cyl(7, 7, z, z, math.max(0, 3 - z // 5), z % 3 == 0 and 13 or 12) end end
function builders.house(m) m.box(1, 3, 0, 13, 11, 7, 15); for z = 8, 13 do m.box(z - 7, 2, z, 21 - z, 12, z, 14) end
  m.box(6, 2, 0, 8, 2, 4, 7); m.box(10, 2, 3, 11, 2, 4, 12) end
function builders.lamp(m) m.cyl(7, 7, 0, 10, 0, 24); m.box(6, 6, 11, 8, 8, 13, 19); m.box(5, 5, 14, 9, 9, 14, 24) end
function builders.fence(m) for x = 0, 14, 4 do m.box(x, 7, 0, x, 7, 6, 6) end; m.box(0, 7, 2, 14, 7, 2, 6); m.box(0, 7, 5, 14, 7, 5, 6) end
function builders.cactus(m) m.cyl(7, 7, 0, 12, 1, 17); m.box(3, 7, 5, 6, 7, 5, 17); m.box(3, 7, 5, 3, 7, 9, 17)
  m.box(8, 7, 7, 11, 7, 7, 17); m.box(11, 7, 7, 11, 7, 10, 17) end
function builders.snowman(m) m.ball(7, 7, 3, 3, 16); m.ball(7, 7, 8, 2, 16); m.set(7, 5, 8, 18); m.set(6, 5, 9, 24); m.set(8, 5, 9, 24) end
function builders.potion(m) m.ball(7, 7, 3, 3, 9); m.cyl(7, 7, 6, 8, 1, 13); m.cyl(7, 7, 9, 9, 1, 6) end
function builders.sword(m) m.box(7, 7, 0, 7, 7, 3, 7); m.box(5, 7, 4, 9, 7, 4, 8); m.box(7, 7, 5, 7, 7, 14, 21) end
function builders.shield(m) m.box(3, 7, 2, 11, 7, 11, 22); m.box(6, 6, 5, 8, 6, 8, 8) end
function builders.flag(m) m.box(2, 7, 0, 2, 7, 14, 21); m.box(3, 7, 9, 10, 7, 14, 9) end
function builders.bench(m) m.box(1, 5, 3, 13, 9, 3, 6); m.box(2, 6, 0, 2, 8, 2, 7); m.box(12, 6, 0, 12, 8, 2, 7); m.box(1, 9, 4, 13, 9, 7, 6) end
function builders.flower(m) m.box(7, 7, 0, 7, 7, 5, 17); m.ball(7, 7, 7, 1, 23); m.set(7, 7, 7, 8) end
function builders.statue(m) m.box(4, 4, 0, 10, 10, 2, 5); m.cyl(7, 7, 3, 9, 2, 4); m.ball(7, 7, 11, 2, 4) end
function builders.sign(m) m.box(7, 7, 0, 7, 7, 6, 7); m.box(3, 7, 6, 11, 7, 10, 6) end
function builders.well(m) m.cyl(7, 7, 0, 4, 5, 4); m.cyl(7, 7, 1, 4, 3, 22); for _, x in ipairs({ 2, 12 }) do m.box(x, 7, 5, x, 7, 11, 7) end; m.box(2, 7, 11, 12, 7, 12, 14) end
function builders.tent(m) for z = 0, 9 do m.box(z // 1 + 1, 2, z, 13 - z, 12, z, z % 2 == 0 and 9 or 10) end end
function builders.gem(m) for z = 0, 6 do m.cyl(7, 7, z, z, math.min(z, 6 - z) + 1, 12) end end
function builders.key(m) m.cyl(4, 7, 4, 4, 2, 8); m.box(6, 7, 4, 13, 7, 4, 8); m.box(11, 7, 2, 11, 7, 3, 8); m.box(13, 7, 2, 13, 7, 3, 8) end
function builders.heart(m) m.ball(5, 7, 8, 2, 9); m.ball(9, 7, 8, 2, 9); for z = 2, 8 do m.box(7 - (z - 2) // 1 + 0, 6, z, 7 + (z - 2), 8, z, 9) end end
function builders.star(m) for i = 0, 4 do local a = i / 5 * 2 * math.pi
  for t = 0, 5 do m.set(7 + math.floor(math.cos(a) * t + 0.5), 7, 7 + math.floor(math.sin(a) * t + 0.5), 8) end end; m.ball(7, 7, 7, 2, 8) end
function builders.coin(m) m.cyl(7, 7, 6, 7, 4, 8) end
function builders.cupcake(m) m.cyl(7, 7, 0, 3, 3, 6); m.ball(7, 7, 5, 3, 23); m.set(7, 7, 9, 9) end
function builders.robot(m) m.box(4, 5, 0, 10, 9, 1, 21); m.box(3, 5, 2, 11, 9, 8, 21); m.box(5, 5, 9, 9, 9, 12, 21)
  m.set(6, 4, 11, 12); m.set(8, 4, 11, 12); m.set(7, 7, 13, 9) end

vox.names = { "tree", "pine", "bush", "rock", "boulder", "crate", "chest", "barrel", "mushroom", "crystal",
  "house", "lamp", "fence", "cactus", "snowman", "potion", "sword", "shield", "flag", "bench", "flower",
  "statue", "sign", "well", "tent", "gem", "key", "heart", "star", "cupcake" }

function vox.build(name, seed)
  local m = model(16)
  builders[name](m, noise.rng(seed))
  return vox.file(16, 16, 16, { m.list() }, vox.palette)
end

-- Animated models: several frames in one file.
vox.anim_names = { "spinning_coin", "bouncing_slime", "torch", "pulsing_gem", "waving_robot" }
function vox.build_anim(name)
  local frames = {}
  for f = 1, 4 do
    local m = model(16)
    if name == "spinning_coin" then
      local w = ({ 4, 2, 0, 2 })[f]
      for z = 3, 11 do for x = 7 - w, 7 + w do if (x - 7) ^ 2 / math.max(w * w, 1) + (z - 7) ^ 2 / 16 <= 1 then m.set(x, 7, z, 8) end end end
    elseif name == "bouncing_slime" then
      local h = ({ 4, 5, 6, 5 })[f]
      for z = 0, h do m.cyl(7, 7, z, z, math.floor(5 * math.sqrt(1 - (z / (h + 1)) ^ 2)), 20) end
      m.set(5, 2, h - 1, 24); m.set(9, 2, h - 1, 24)
    elseif name == "torch" then
      m.cyl(7, 7, 0, 7, 0, 7)
      for z = 8, 8 + f + 1 do m.cyl(7 + (z + f) % 2 - 1, 7, z, z, math.max(0, 2 - (z - 8) // 2), z < 10 and 19 or 18) end
    elseif name == "pulsing_gem" then
      local r = ({ 3, 4, 5, 4 })[f]
      for z = 0, 2 * r do m.cyl(7, 7, z, z, math.min(z, 2 * r - z) // 2 + 1, z == r and 13 or 12) end
    else
      builders.robot(m)
      m.box(12, 7, 5 + f, 12, 7, 7 + f, 21)
    end
    frames[f] = m.list()
  end
  return vox.file(16, 16, 16, frames, vox.palette)
end

-- Sprite -> voxel extrusion: each opaque pixel becomes a column whose thickness grows toward the
-- middle of the shape, so flat pixel art turns into a puffy 3D toy. grids: frames of 16x16 cells
-- (KITE palette indices, -1 = empty). The .vox palette holds the 32 KITE colours at 1..32.
function vox.kite_palette(kite_rgb)
  local pal = {}
  for i, c in ipairs(kite_rgb) do pal[i] = { (c >> 16) & 255, (c >> 8) & 255, c & 255 } end
  return pal
end

function vox.extrude_frame(g)
  local out = {}
  local function opaque(x, y) return x >= 0 and y >= 0 and x < 16 and y < 16 and g[y][x] >= 0 end
  for y = 0, 15 do
    for x = 0, 15 do
      if opaque(x, y) then
        local d = 0 -- distance to the outline, at most 3
        while d < 3 and opaque(x - d - 1, y) and opaque(x + d + 1, y) and opaque(x, y - d - 1) and opaque(x, y + d + 1) do d = d + 1 end
        for dy = -d, d do out[#out + 1] = { x, 7 + dy, 15 - y, g[y][x] + 1 } end
      end
    end
  end
  return out
end

function vox.extrude(frames, kite_rgb)
  local list = {}
  for i, g in ipairs(frames) do list[i] = vox.extrude_frame(g) end
  return vox.file(16, 16, 16, list, vox.kite_palette(kite_rgb))
end

return vox
