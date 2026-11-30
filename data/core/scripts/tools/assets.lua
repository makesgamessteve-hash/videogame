-- Asset generator: `bytestorm --tool assets --out data/core` regenerates every procedural asset
-- (textures, sprites, voxel models) and the credits manifest. Deterministic for a given seed.
local noise = require("lib.noise")
local util = require("lib.util")

local SEED = 2026
local gen = {}

local function clamp8(x) return math.floor(util.clamp(x, 0, 1) * 255 + 0.5) end

local function texture(w, h, fn)
  local t = bs.texture_new(w, h)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local r, g, b, a = fn(x / w, y / h, x, y)
      bs.texture_set(t, x, y, util.rgba(clamp8(r), clamp8(g), clamp8(b), clamp8(a or 1)))
    end
  end
  return t
end

-- ---- tileable surface textures (64x64) ----
gen.textures = {
  wood_floor = function()
    local grain, n = noise.fbm(SEED + 1, 4, 3), noise.rng(SEED + 2)
    local planks = {}
    for i = 0, 3 do planks[i] = 0.8 + n() * 0.35 end
    return texture(64, 64, function(u, v, x)
      local plank = math.floor(v * 4)
      local k = planks[plank] * (0.8 + grain(u * 0.25, v * 4) * 0.4)
      local seam = (math.floor(v * 64) % 16 == 0) and 0.55 or 1
      return 0.55 * k * seam, 0.36 * k * seam, 0.2 * k * seam
    end)
  end,
  wood = function()
    local grain = noise.fbm(SEED + 3, 2, 3)
    return texture(64, 64, function(u, v)
      local k = 0.82 + 0.18 * math.sin((u + grain(u, v) * 0.5) * 18)
      return 0.5 * k, 0.33 * k, 0.19 * k
    end)
  end,
  wallpaper = function()
    local fuzz = noise.fbm(SEED + 4, 8, 2)
    return texture(64, 64, function(u, v, x, y)
      local d = (math.abs((x % 16) - 8) + math.abs((y % 16) - 8)) == 6 and 0.88 or 1
      local k = (0.95 + fuzz(u, v) * 0.1) * d
      return 0.56 * k, 0.62 * k, 0.78 * k
    end)
  end,
  plaster = function()
    local f = noise.fbm(SEED + 5, 8, 3)
    return texture(64, 64, function(u, v)
      local k = 0.86 + f(u, v) * 0.12
      return k, k * 0.98, k * 0.94
    end)
  end,
  carpet = function()
    local f = noise.fbm(SEED + 6, 16, 2)
    return texture(64, 64, function(u, v, x, y)
      local border = (x < 4 or y < 4 or x > 59 or y > 59) and 0.6 or 1
      local k = (0.75 + f(u, v) * 0.4) * border
      return 0.62 * k, 0.2 * k, 0.22 * k
    end)
  end,
  quilt = function()
    local colors = { { 0.3, 0.45, 0.8 }, { 0.95, 0.85, 0.4 }, { 0.4, 0.7, 0.5 }, { 0.85, 0.45, 0.4 } }
    local f = noise.fbm(SEED + 7, 16, 2)
    return texture(64, 64, function(u, v, x, y)
      local c = colors[((x // 16) + (y // 16) * 3) % 4 + 1]
      local stitch = (x % 16 == 0 or y % 16 == 0) and 0.75 or 1
      local k = (0.9 + f(u, v) * 0.15) * stitch
      return c[1] * k, c[2] * k, c[3] * k
    end)
  end,
  metal = function()
    local f = noise.fbm(SEED + 8, 32, 2)
    return texture(64, 64, function(u, v)
      local k = 0.55 + f(u * 0.1, v) * 0.2
      return k, k, k * 1.05
    end)
  end,
  books = function()
    local n = noise.rng(SEED + 9)
    local spines = {}
    for i = 0, 15 do spines[i] = { n(), n(), n(), 0.55 + n() * 0.45 } end
    return texture(64, 64, function(_, v, x)
      local s = spines[x // 4]
      if x % 4 == 3 or v > s[4] then return 0.08, 0.06, 0.05 end
      local band = (math.abs(v - 0.2) < 0.03 or math.abs(v - s[4] + 0.15) < 0.02) and 1.6 or 1
      return (0.25 + s[1] * 0.6) * band, (0.15 + s[2] * 0.45) * band, (0.15 + s[3] * 0.5) * band
    end)
  end,
}

-- ---- sprites ----
-- Pixel the cat, 4 frames of 16x16 (tail swish). '.' = transparent.
local CAT = {
  "................",
  "................",
  "..#...#.........",
  "..##.##.........",
  "..#####.........",
  "..#o#o#.........",
  "..#####.........",
  "...###..........",
  "..#####.......t.",
  ".#######.....tt.",
  ".########...tt..",
  ".#########.tt...",
  ".##########t....",
  ".#########......",
  "..#..#..#..#....",
  "..#..#..#..#....",
}
local TAILS = { { 14, 8 }, { 15, 7 }, { 14, 6 }, { 15, 7 } } -- tail tip per frame

gen.sprites = {
  pixel_cat = function()
    local fur, eye, dark = { 0.95, 0.6, 0.25 }, { 0.2, 0.9, 0.4 }, { 0.7, 0.4, 0.15 }
    return texture(64, 16, function(_, _, x, y)
      local frame, cx = x // 16, x % 16
      local ch = CAT[y + 1]:sub(cx + 1, cx + 1)
      local tip = TAILS[frame + 1]
      if cx == tip[1] and y == tip[2] then ch = "t" end
      if ch == "#" then return fur[1], fur[2], fur[3], 1 end
      if ch == "o" then return eye[1], eye[2], eye[3], 1 end
      if ch == "t" then return dark[1], dark[2], dark[3], 1 end
      return 0, 0, 0, 0
    end)
  end,
}

-- ---- voxel models (MagicaVoxel .vox) ----
local function vox_file(sx, sy, sz, frames, palette)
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

gen.voxels = {
  -- A toy robot, 8x6x12 voxels, two frames (arm waving). Colours: 1 body, 2 eyes, 3 antenna tip.
  robot = function()
    local frames = {}
    for f = 1, 2 do
      local v = {}
      local function add(x, y, z, c) v[#v + 1] = { x, y, z, c } end
      for x = 2, 5 do for y = 1, 4 do for z = 0, 1 do add(x, y, z, 1) end end end      -- feet/legs
      for x = 1, 6 do for y = 1, 4 do for z = 2, 6 do add(x, y, z, 1) end end end      -- body
      for x = 2, 5 do for y = 1, 4 do for z = 7, 9 do add(x, y, z, 1) end end end      -- head
      add(2, 0, 8, 2); add(5, 0, 8, 2)                                                  -- eyes (front is -y)
      add(3, 2, 10, 1); add(3, 2, 11, 3)                                                -- antenna
      add(0, 2, 5, 1); add(0, 2, 4, 1)                                                  -- left arm
      if f == 1 then add(7, 2, 5, 1); add(7, 2, 4, 1) else add(7, 2, 6, 1); add(7, 2, 7, 1) end
      frames[f] = v
    end
    return vox_file(8, 6, 12, frames, { { 120, 140, 170 }, { 80, 255, 160 }, { 255, 80, 80 } })
  end,
}

local CREDIT_HEADER = [[
# Generated assets

Produced by `bytestorm --tool assets --out data/core` from `scripts/tools/assets.lua` (seed %d).
License: CC BY 4.0, Copyright (c) 2026 Steve (see LICENSE-ASSETS.md).

| File | Generator |
|---|---|
]]

return function(out)
  local written = {}
  local function emit(dir, name, ok)
    if not ok then error("could not write " .. dir .. "/" .. name) end
    written[#written + 1] = string.format("| `%s/%s` | `%s` |", dir, name, dir)
  end
  for _, dir in ipairs({ "textures", "sprites", "voxels" }) do bs.mkdir(out .. "/" .. dir) end
  for _, kind in ipairs({ "textures", "sprites" }) do
    local names = {}
    for name in pairs(gen[kind]) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      emit(kind, name .. ".png", bs.png_write(out .. "/" .. kind .. "/" .. name .. ".png", gen[kind][name]()))
    end
  end
  for name, fn in pairs(gen.voxels) do
    emit("voxels", name .. ".vox", bs.write_file(out .. "/voxels/" .. name .. ".vox", fn()))
  end
  table.sort(written)
  bs.write_file(out .. "/CREDITS-generated.md", string.format(CREDIT_HEADER, SEED) .. table.concat(written, "\n") .. "\n")
  bs.log("generated " .. #written .. " assets into " .. out)
  return written
end
