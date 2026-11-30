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
  grass = function()
    local f, g = noise.fbm(SEED + 20, 8, 3), noise.rng(SEED + 21)
    return texture(64, 64, function(u, v)
      local k = 0.7 + f(u, v) * 0.5
      local blade = g() < 0.08 and 1.25 or 1
      return 0.22 * k * blade, 0.48 * k * blade, 0.18 * k
    end)
  end,
  asphalt = function()
    local f = noise.fbm(SEED + 22, 16, 2)
    return texture(64, 64, function(u, v, x)
      local k = 0.28 + f(u, v) * 0.12
      local line = (x >= 30 and x <= 33 and (v * 4) % 1 < 0.5) and 2.6 or 1
      return k * line, k * line, k * (line > 1 and 0.6 or 1.05) * line
    end)
  end,
  brick = function()
    local f = noise.fbm(SEED + 23, 8, 2)
    return texture(64, 64, function(u, v, x, y)
      local row = y // 8
      local mortar = y % 8 == 7 or (x + (row % 2) * 8) % 16 == 15
      if mortar then return 0.75, 0.72, 0.68 end
      local k = 0.75 + f(u, v) * 0.35
      return 0.62 * k, 0.28 * k, 0.2 * k
    end)
  end,
  roof = function()
    local f = noise.fbm(SEED + 24, 8, 2)
    return texture(64, 64, function(u, v, x, y)
      local k = (0.75 + f(u, v) * 0.3) * ((y % 8 < 2) and 0.7 or 1) * (((x + (y // 8) % 2 * 4) % 8 == 0) and 0.8 or 1)
      return 0.45 * k, 0.16 * k, 0.14 * k
    end)
  end,
  stucco = function()
    local f = noise.fbm(SEED + 25, 16, 3)
    return texture(64, 64, function(u, v)
      local k = 0.85 + f(u, v) * 0.15
      return 0.92 * k, 0.86 * k, 0.72 * k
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

-- ---- cartridge sprite sheets (KITE palette, 16x16 cells, 8 per row) ----
-- Characters: '.' transparent, '0'..'9' and 'a'..'v' = KITE palette colour 0..31.
local px = require("tools.gen.pixels")
local gvox = require("tools.gen.voxels")
local gsnd = require("tools.gen.sounds")
local gmusic = require("tools.gen.music")
local gsamples = require("tools.gen.samples")
local json = require("lib.json")

local function sheet(cells, rows)
  local grids = {}
  for cell, art in pairs(cells) do
    local g = {}
    for y = 0, 15 do
      g[y] = {}
      for x = 0, 15 do
        local ch = art[y + 1]:sub(x + 1, x + 1)
        g[y][x] = ch == "." and -1 or tonumber(ch, 32)
      end
    end
    grids[cell] = g
  end
  return px.sheet(grids, rows)
end

local GARDEN = {
  [0] = { -- grass
    "3333333333333333", "333b333333333b33", "3333333333333333", "33333333b3333333",
    "3333333333333333", "3b33333333333333", "333333333333b333", "3333333333333333",
    "33333b3333333333", "3333333333333333", "333333333b333333", "3333333333333333",
    "3b33333333333b33", "3333333333333333", "333333b333333333", "3333333333333333" },
  [1] = { -- hedge
    "3bb33bbb33bb33b3", "bbbbbbbbbbbbbbbb", "b3bbbb3bbbbb3bbb", "bbbbbbbbbbbbbbbb",
    "bb3bbbbb3bbbbb3b", "bbbbbbbbbbbbbbbb", "bbbbb3bbbbbb3bbb", "b3bbbbbbb3bbbbbb",
    "bbbbbbbbbbbbbbbb", "bbb3bbbbbbbb3bbb", "bbbbbbb3bbbbbbbb", "b3bbbbbbbbbbbbb3",
    "bbbbbb3bbbb3bbbb", "3bbbbbbbbbbbbbbb", "33333333333333333", "0000000000000000" },
  [2] = { -- pond water
    "cccccccccccccccc", "cc77cccccccccccc", "cccccccccc77cccc", "cccccccccccccccc",
    "c1111ccccccccccc", "cccccccc1111cccc", "cccccccccccccccc", "ccccc77ccccccccc",
    "cccccccccccccccc", "cccccccccccc77cc", "cc1111cccccccccc", "cccccccccccccccc",
    "cccccccc1111cccc", "cccccccccccccccc", "c77ccccccccccccc", "cccccccccccccccc" },
  [3] = { -- lantern
    "3333333333333333", "333333aaaa333333", "33333aaaaaa33333", "33333a9779a33333",
    "33333a7777a33333", "33333a9779a33333", "33333aaaaaa33333", "3333335555333333",
    "3333333553333333", "3333333553333333", "3333333553333333", "3333333553333333",
    "3333333553333333", "3333355555533333", "3333555555553333", "3333333333333333" },
  [4] = { -- garden gate (exit)
    "3333333333333333", "3334444444444333", "3344444444444433", "3440000000000443",
    "3400000000000043", "3400000000000043", "3400000000000043", "340000000000a043",
    "3400000000000043", "3400000000000043", "3400000000000043", "3400000000000043",
    "3400000000000043", "3400000000000043", "3444444444444443", "3333333333333333" },
  [8] = { -- the kid
    "................", "......4444......", ".....444444.....", ".....4ffff4.....",
    ".....f0ff0f.....", ".....ffffff.....", "......f88f......", ".....cccccc.....",
    "....cccccccc....", "...fccccccccf...", "...f.cccccc.f...", ".....111111.....",
    ".....11..11.....", ".....11..11.....", ".....44..44.....", "................" },
  [9] = { -- slime
    "................", "................", "................", "................",
    "................", "......bbbb......", "....bbbbbbbb....", "...bbbbbbbbbb...",
    "..bb7bbbbb7bbb..", "..bb0bbbbb0bbb..", "..bbbbbbbbbbbb..", "..bbbb3333bbbb..",
    "..bbbbbbbbbbbb..", "...3bbbbbbbb3...", "....33333333....", "................" },
  [10] = { -- Big Weed (boss)
    "......8888......", ".....888888.....", "....88a88a88....", ".....888888.....",
    "......b33b......", "...bb.b33b.bb...", "..bbbbb33bbbbb..", ".bb0bbb33bbb0bb.",
    ".b000bb33bb000b.", "..bb.bb33bb.bb..", ".....bb33bb.....", "....bbb33bbb....",
    "...bbbb33bbbb...", "..33333333333...", ".3333333333333..", "................" },
  [11] = { -- coin
    "................", "................", "................", "......aaaa......",
    ".....aaaaaa.....", "....aa9999aa....", "....aa9aa9aa....", "....aa9aa9aa....",
    "....aa9aa9aa....", "....aa9999aa....", ".....aaaaaa.....", "......aaaa......",
    "................", "................", "................", "................" },
  [12] = { -- speed boots
    "................", "................", "................", "................",
    "....88....88....", "....88....88....", "....88....88....", "....88....88....",
    "....888...888...", "....8888..8888..", "...88888.88888..", "...77777.77777..",
    "................", "................", "................", "................" },
}

local BUGS = {}
for k, v in pairs(GARDEN) do BUGS[k] = v end
for k, v in pairs({
  [9] = {
    "................",
    "................",
    "................",
    ".......00.......",
    "......0000......",
    "....88800888....",
    "...8888008888...",
    "..880880088088..",
    "..888880088888..",
    "..880888888088..",
    "..888880088888..",
    "...8808888088...",
    "....88888888....",
    ".....0....0.....",
    "....0......0....",
    "................",
  },
  [10] = {
    "..0..........0..",
    "...0........0...",
    "....0......0....",
    ".....044440.....",
    "....44444444....",
    "...4444004444...",
    "..442444444244..",
    "..444444444444..",
    ".44444400444444.",
    ".42444400444424.",
    ".44444400444444.",
    "..444444444444..",
    "...4444444444...",
    "..0..0....0..0..",
    ".0..0......0..0.",
    "................",
  },
  [11] = {
    "................",
    "................",
    "..ee........ee..",
    ".eeee..0..eeee..",
    ".eaeee.0.eeeae..",
    ".eeeee000eeeee..",
    "..eeee000eeee...",
    "...ee.000.ee....",
    "..eeee000eeee...",
    ".eaeee.0.eeeae..",
    ".eeee..0..eeee..",
    "..ee.......ee...",
    "................",
    "................",
    "................",
    "................",
  },
  [12] = {
    "................",
    ".......7777.....",
    "......7.7.77....",
    "......77.7.7....",
    "......7.7.77....",
    ".......7777.....",
    "......44........",
    ".....44.........",
    "....44..........",
    "...44...........",
    "..44............",
    ".44.............",
    "................",
    "................",
    "................",
    "................",
  },
}) do BUGS[k] = v end

gen.carts = {
  pixel_garden = function() return sheet(GARDEN, 2) end,
  garden_blocks = function() return sheet(GARDEN, 2) end,
  bug_catcher = function() return sheet(BUGS, 2) end,
  fractal_forest = function() return sheet(GARDEN, 2) end,
}

-- ---- voxel models (MagicaVoxel .vox) ----
local vox_file = gvox.file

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

-- ---- the sample library ----
local function library(out, emit)
  local dir = out .. "/library"
  for _, sub in ipairs({ "sprites", "songs", "voxels" }) do bs.mkdir(dir .. "/" .. sub) end
  local index = { themes = {} }
  for i, theme in ipairs(px.themes) do
    local cells, idx = px.theme_cells(theme, SEED + i * 1000)
    emit("library/sprites", theme.name .. ".png", bs.png_write(dir .. "/sprites/" .. theme.name .. ".png", px.sheet(cells, px.SHEET_ROWS)))
    idx.name, idx.file = theme.name, theme.name .. ".png"
    index.themes[#index.themes + 1] = idx
  end
  emit("library/sprites", "index.json", bs.write_file(dir .. "/sprites/index.json", json.encode(index)))
  emit("library", "sounds.json", bs.write_file(dir .. "/sounds.json", json.encode(gsnd.effects(SEED))))
  emit("library", "instruments.json", bs.write_file(dir .. "/instruments.json", json.encode(gsnd.presets())))
  for _, spec in ipairs(gmusic.songs) do
    emit("library/songs", spec.name .. ".json", bs.write_file(dir .. "/songs/" .. spec.name .. ".json", json.encode(gmusic.compose(spec))))
  end
  local vindex = { models = {}, animated = {} }
  for i, name in ipairs(gvox.names) do
    emit("library/voxels", name .. ".vox", bs.write_file(dir .. "/voxels/" .. name .. ".vox", gvox.build(name, SEED + i)))
    vindex.models[#vindex.models + 1] = name
  end
  for _, name in ipairs(gvox.anim_names) do
    emit("library/voxels", name .. ".vox", bs.write_file(dir .. "/voxels/" .. name .. ".vox", gvox.build_anim(name)))
    vindex.animated[#vindex.animated + 1] = name
  end
  -- extruded from the sprite library: props and items as models, creatures as 2-frame animations
  for i, theme in ipairs(px.themes) do
    local cells, idx = px.theme_cells(theme, SEED + i * 1000)
    local fixed, animated = 0, 0
    for _, s in ipairs(idx.sprites) do
      local fixed_kind = s.cell >= 24 and s.cell < 30 or s.cell >= 32 + 38
      if fixed_kind and fixed < 27 then
        local name = theme.name .. "_" .. s.name
        emit("library/voxels", name .. ".vox", bs.write_file(dir .. "/voxels/" .. name .. ".vox", gvox.extrude({ cells[s.cell] }, px.palette)))
        vindex.models[#vindex.models + 1] = name
        fixed = fixed + 1
      end
    end
    for _, a in ipairs(idx.anims) do
      if animated < 10 then
        local name = theme.name .. "_" .. a.name
        local frames = { cells[a.frames[1]], cells[a.frames[2]] }
        emit("library/voxels", name .. ".vox", bs.write_file(dir .. "/voxels/" .. name .. ".vox", gvox.extrude(frames, px.palette)))
        vindex.animated[#vindex.animated + 1] = name
        animated = animated + 1
      end
    end
  end
  emit("library/voxels", "index.json", bs.write_file(dir .. "/voxels/index.json", json.encode(vindex)))
  -- sample carts: four kinds of game in five languages, plus assembler demos
  local presets = gsnd.presets()
  local songs = {}
  for _, spec in ipairs(gmusic.songs) do songs[spec.name] = gmusic.compose(spec) end
  for _, s in ipairs(gsamples.carts(px.themes, SEED)) do
    local base = out .. "/carts/" .. s.id
    bs.mkdir(base)
    local info = s.info
    if info.music then
      if not songs[info.music] then info.music = "sunny_garden" end -- only 50 songs: not every theme has every mood
      local song = songs[info.music]
      info.songs = { [info.music] = song }
      info.instruments = {}
      for _, t in ipairs(song.tracks) do info.instruments[t.instrument] = presets[t.instrument] end
    end
    emit("carts/" .. s.id, "cart.json", bs.write_file(base .. "/cart.json", json.encode(info)))
    emit("carts/" .. s.id, info.code, bs.write_file(base .. "/" .. info.code, s.code))
    if s.levels then
      bs.mkdir(base .. "/levels")
      for name, level in pairs(s.levels) do
        emit("carts/" .. s.id .. "/levels", name .. ".json", bs.write_file(base .. "/levels/" .. name .. ".json", json.encode(level)))
      end
      local i = 0
      for k, t in ipairs(px.themes) do if t == s.theme then i = k end end
      local cells = px.theme_cells(s.theme, SEED + i * 1000)
      emit("carts/" .. s.id, "sprites.png", bs.png_write(base .. "/sprites.png", px.sheet(cells, 4)))
    end
  end
  -- Dungeon Dash is built from the library's dungeon sheet
  bs.mkdir(out .. "/carts/dungeon_dash")
  local cells = px.theme_cells(px.themes[1], SEED + 1000)
  emit("carts/dungeon_dash", "sprites.png", bs.png_write(out .. "/carts/dungeon_dash/sprites.png", px.sheet(cells, 4)))
end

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
  for name, fn in pairs(gen.carts) do
    bs.mkdir(out .. "/carts/" .. name)
    emit("carts/" .. name, "sprites.png", bs.png_write(out .. "/carts/" .. name .. "/sprites.png", fn()))
  end
  library(out, emit)
  table.sort(written)
  bs.write_file(out .. "/CREDITS-generated.md", string.format(CREDIT_HEADER, SEED) .. table.concat(written, "\n") .. "\n")
  bs.log("generated " .. #written .. " assets into " .. out)
  return written
end
