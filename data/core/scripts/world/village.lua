-- Willowbrook (Weidenbach): the street outside your house and the park, built procedurally.
-- Metres; x runs east 0..48, z runs south 0..36. Your front door is at (9, 12).
local shapes = require("lib.shapes")

local village = { spawn = { x = 9, y = 0, z = 13.4, yaw = math.pi }, door = { x = 9, z = 12.3 } }

local function box(x0, y0, z0, x1, y1, z1) return { min = { x = x0, y = y0, z = z0 }, max = { x = x1, y = y1, z = z1 } } end

village.houses = {
  { x0 = 4, z0 = 2, x1 = 14, z1 = 12, h = 5, mat = "stucco", mine = true },
  { x0 = 18, z0 = 2, x1 = 26, z1 = 10, h = 4.5, mat = "brick" },
  { x0 = 30, z0 = 3, x1 = 38, z1 = 11, h = 5, mat = "stucco" },
  { x0 = 6, z0 = 24, x1 = 14, z1 = 32, h = 4.5, mat = "brick" },
  { x0 = 34, z0 = 24, x1 = 44, z1 = 32, h = 5.5, mat = "stucco" },
}
village.trees = { { 19, 23, "tree" }, { 28, 24, "pine" }, { 20, 33, "tree" }, { 29, 32, "pine" }, { 31, 27, "bush" },
                  { 2, 20, "pine" }, { 46, 20, "tree" }, { 16, 13, "bush" }, { 40, 13, "bush" } }
village.lamps = { { 6, 13 }, { 18, 13 }, { 30, 13 }, { 42, 13 }, { 12, 21 }, { 36, 21 } }
village.pond = { 22, 27, 27, 31 }
village.slide = { x = 25, z = 23.5 }
village.rifts = { { x = 24, z = 17 }, { x = 40, z = 28 }, { x = 4, z = 22 }, { x = 32, z = 16 } }
village.puddles = { { 10, 15, 12, 16.2 }, { 27, 17.5, 29.5, 18.6 }, { 38, 14.8, 39.6, 16 } }

village.materials = {
  grass = { tex = "textures/grass.png", tile = 2 }, asphalt = { tex = "textures/asphalt.png", tile = 6 },
  stucco = { tex = "textures/stucco.png", tile = 2 }, brick = { tex = "textures/brick.png", tile = 1.5 },
  roof = { tex = "textures/roof.png", tile = 1.5 }, wood = { tex = "textures/wood.png", tile = 1 },
}

-- Solid boxes for collision: houses, trees, lamp posts, the slide, and the edge of the world.
function village.colliders()
  local out = {}
  for _, h in ipairs(village.houses) do out[#out + 1] = box(h.x0, 0, h.z0, h.x1, h.h, h.z1) end
  for _, t in ipairs(village.trees) do out[#out + 1] = box(t[1] - 0.35, 0, t[2] - 0.35, t[1] + 0.35, 3, t[2] + 0.35) end
  for _, l in ipairs(village.lamps) do out[#out + 1] = box(l[1] - 0.15, 0, l[2] - 0.15, l[1] + 0.15, 3, l[2] + 0.15) end
  out[#out + 1] = box(village.slide.x - 0.5, 0, village.slide.z - 1.5, village.slide.x + 0.5, 1.6, village.slide.z + 1.5)
  local p = village.pond
  out[#out + 1] = box(p[1], -1, p[2], p[3], 0.3, p[4])
  out[#out + 1] = box(-20, -1, -20, 68, 0, 56) -- the ground
  out[#out + 1] = box(-1, 0, -1, 0, 5, 37)
  out[#out + 1] = box(48, 0, -1, 49, 5, 37)
  out[#out + 1] = box(-1, 0, -1, 49, 5, 0)
  out[#out + 1] = box(-1, 0, 36, 49, 5, 37)
  return out
end

local function roof(b, h)
  local y0, y1, zm = h.h, h.h + 2.2, (h.z0 + h.z1) / 2
  local x0, x1, z0, z1 = h.x0 - 0.4, h.x1 + 0.4, h.z0 - 0.4, h.z1 + 0.4
  b:quad({ x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, zm }, { x0, y1, zm }, { 0, 0.7, 0.7 })
  b:quad({ x1, y0, z0 }, { x0, y0, z0 }, { x0, y1, zm }, { x1, y1, zm }, { 0, 0.7, -0.7 })
end

-- Meshes per material plus voxel props. Returns {parts = {{mesh, opts}}, props = {...}}.
function village.build()
  local B = {}
  for name, m in pairs(village.materials) do B[name] = shapes.builder(m.tile) end
  B.grass:quad({ -20, 0, 56 }, { 68, 0, 56 }, { 68, 0, -20 }, { -20, 0, -20 }, { 0, 1, 0 }, { 0, 0, 44, 0, 44, 38, 0, 38 })
  B.asphalt:box(-20, 0, 14, 68, 0.02, 20.5, { "bottom" })
  B.asphalt:box(18, 0, 20.5, 30, 0.02, 21.5, { "bottom" })
  for _, h in ipairs(village.houses) do
    B[h.mat]:box(h.x0, 0, h.z0, h.x1, h.h, h.z1, { "top", "bottom" })
    roof(B.roof, h)
    B.wood:box((h.x0 + h.x1) / 2 - 0.6, 0, h.z1, (h.x0 + h.x1) / 2 + 0.6, 2.2, h.z1 + 0.08) -- front door
  end
  local sx, sz = village.slide.x, village.slide.z
  B.wood:box(sx - 0.5, 0, sz - 1.5, sx + 0.5, 1.6, sz - 1.2)
  B.wood:box(sx - 0.45, 0.2, sz - 1.2, sx + 0.45, 0.3, sz + 1.5)
  for x = 16, 31, 1.5 do B.wood:box(x, 0, 34.8, x + 0.12, 1, 34.92) end
  B.wood:box(16, 0.6, 34.8, 31.5, 0.7, 34.92)
  local parts = {}
  for _, name in ipairs({ "grass", "asphalt", "stucco", "brick", "roof", "wood" }) do
    parts[#parts + 1] = { mesh = B[name]:build(), opts = { tex = assert(bs.texture(village.materials[name].tex)), rough = 0.85 } }
  end
  local windows = shapes.builder()
  for _, h in ipairs(village.houses) do
    for _, x in ipairs({ h.x0 + 1.5, h.x1 - 2.5 }) do
      windows:quad({ x, 1.6, h.z1 + 0.02 }, { x + 1, 1.6, h.z1 + 0.02 }, { x + 1, 2.8, h.z1 + 0.02 }, { x, 2.8, h.z1 + 0.02 }, { 0, 0, 1 })
    end
  end
  local props = {}
  local cache = {}
  local function vox(name)
    if not cache[name] then
      local v = assert(bs.vox_load("library/voxels/" .. name .. ".vox"))
      cache[name] = { mesh = bs.vox_mesh(v, 1), pal = bs.vox_palette(v) }
    end
    return cache[name]
  end
  for _, t in ipairs(village.trees) do
    local v = vox(t[3])
    props[#props + 1] = { mesh = v.mesh, opts = { x = t[1], y = 0, z = t[2], scale = t[3] == "bush" and 0.12 or 0.25, tex = v.pal } }
  end
  for _, l in ipairs(village.lamps) do
    local v = vox("lamp")
    props[#props + 1] = { mesh = v.mesh, opts = { x = l[1], y = 0, z = l[2], scale = 0.22, tex = v.pal } }
  end
  local bench = vox("bench")
  props[#props + 1] = { mesh = bench.mesh, opts = { x = 23, y = 0, z = 25, scale = 0.12, tex = bench.pal } }
  return { parts = parts, props = props, windows = windows:build() }
end

return village
