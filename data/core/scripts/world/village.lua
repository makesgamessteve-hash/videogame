-- Willowbrook (Weidenbach), built procedurally: the street outside your house, the park, the river
-- with its bridge, the clock tower and the village square. Metres; x runs east 0..64, z runs south
-- 0..52. Your front door is at (9, 12). Each district has its own places where storm rifts open.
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
village.trees = { { 19, 23, "tree" }, { 28, 24, "pine" }, { 20, 33, "tree" }, { 29, 32, "pine" }, { 18, 26, "bush" },
                  { 2, 20, "pine" }, { 46, 20, "tree" }, { 16, 13, "bush" }, { 40, 13, "bush" } }
village.lamps = { { 6, 13 }, { 18, 13 }, { 30, 13 }, { 42, 13 }, { 12, 21 }, { 36, 21 } }
village.pond = { 22, 27, 27, 31 }
village.slide = { x = 25, z = 23.5 }
village.rifts = { { x = 24, z = 17 }, { x = 40, z = 28 }, { x = 4, z = 22 }, { x = 32, z = 16 } }

local function rifts(list) local out = {} for i, r in ipairs(list) do out[i] = { x = r[1], z = r[2] } end return out end
village.districts = {
  street = { rifts = village.rifts, start = { x = 9, z = 14 } },
  park = { start = { x = 24.5, z = 21 }, rifts = rifts({ { 22, 24 }, { 29, 33 }, { 18, 30 }, { 31, 25 } }), lava = { { 23.5, 21.5, 26.5, 22.5 }, { 18, 27, 20, 29 }, { 28, 29.5, 30, 31 } } },
  river = { start = { x = 32, z = 35 }, rifts = rifts({ { 10, 47 }, { 40, 47 }, { 56, 46 }, { 24, 49 } }) },
  tower = { start = { x = 46, z = 17 }, rifts = rifts({ { 52, 15 }, { 60, 8 }, { 46, 10 }, { 58, 18 } }) },
  square = { start = { x = 50, z = 21 }, rifts = rifts({ { 52, 26 }, { 60, 33 }, { 50, 34 }, { 62, 24 } }) },
}
village.river = { z0 = 38, z1 = 44 }
village.bridge = { x0 = 30, x1 = 34 }
village.tower = { x0 = 50, z0 = 4, x1 = 58, z1 = 12, h = 18 }
village.square = { x0 = 48, z0 = 22, x1 = 64, z1 = 36 }
village.fountain = { 55, 28, 59, 32 }
village.screen = { x0 = 51, x1 = 61, z = 22.4, y0 = 2, y1 = 7.5 }
-- the people of Willowbrook: id, position, the library sheet and cell their picture comes from
village.npcs = {
  { id = "mo", x = 21, z = 12.8, sheet = "city", cell = 29 },
  { id = "baker", x = 33, z = 12.8, sheet = "candy", cell = 29 },
  { id = "gardener", x = 27, z = 27, sheet = "forest", cell = 29 },
  { id = "fisher", x = 36, z = 45.5, sheet = "ocean", cell = 29 },
  { id = "clockkeeper", x = 48, z = 13, sheet = "desert", cell = 29 },
  { id = "mayor", x = 53, z = 25, sheet = "volcano", cell = 29 },
}
village.trees[#village.trees + 1] = { 8, 48, "pine" }
village.trees[#village.trees + 1] = { 44, 49, "tree" }
village.trees[#village.trees + 1] = { 62, 47, "pine" }
village.trees[#village.trees + 1] = { 15, 50, "tree" }
village.lamps[#village.lamps + 1] = { 50, 21 }
village.lamps[#village.lamps + 1] = { 62, 21 }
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
  out[#out + 1] = box(-20, -1, -20, 84, 0, 72) -- the ground
  out[#out + 1] = box(-1, 0, -1, 0, 5, 53)         -- the edge of the world
  out[#out + 1] = box(64, 0, -1, 65, 5, 53)
  out[#out + 1] = box(-1, 0, -1, 65, 5, 0)
  out[#out + 1] = box(-1, 0, 52, 65, 5, 53)
  local r, b = village.river, village.bridge          -- the river, except where the bridge is
  out[#out + 1] = box(-1, 0, r.z0, b.x0, 0.6, r.z1)
  out[#out + 1] = box(b.x1, 0, r.z0, 65, 0.6, r.z1)
  local t = village.tower
  out[#out + 1] = box(t.x0, 0, t.z0, t.x1, t.h, t.z1)
  local f = village.fountain
  out[#out + 1] = box(f[1], 0, f[2], f[3], 0.8, f[4])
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
  B.asphalt:box(30.5, 0, 20.5, 33.5, 0.02, 38, { "bottom" })      -- the path down to the bridge
  local sq = village.square
  B.asphalt:box(sq.x0, 0, sq.z0, sq.x1, 0.03, sq.z1, { "bottom" }) -- the square
  local br = village.bridge                                        -- bridge deck and rails
  B.wood:box(br.x0, 0, village.river.z0 - 0.5, br.x1, 0.15, village.river.z1 + 0.5, { "bottom" })
  B.wood:box(br.x0, 0.15, village.river.z0, br.x0 + 0.15, 1, village.river.z1)
  B.wood:box(br.x1 - 0.15, 0.15, village.river.z0, br.x1, 1, village.river.z1)
  local t = village.tower                                          -- the clock tower
  B.brick:box(t.x0, 0, t.z0, t.x1, t.h, t.z1, { "bottom" })
  B.roof:box(t.x0 - 0.5, t.h, t.z0 - 0.5, t.x1 + 0.5, t.h + 0.6, t.z1 + 0.5, { "bottom" })
  local f = village.fountain
  B.stucco:box(f[1], 0, f[2], f[3], 0.8, f[4], { "bottom" })
  B.stucco:box((f[1] + f[3]) / 2 - 0.3, 0.8, (f[2] + f[4]) / 2 - 0.3, (f[1] + f[3]) / 2 + 0.3, 2.2, (f[2] + f[4]) / 2 + 0.3, { "bottom" })
  local sc = village.screen                                        -- posts of the big screen
  B.wood:box(sc.x0 - 0.3, 0, sc.z - 0.2, sc.x0, sc.y1, sc.z + 0.2)
  B.wood:box(sc.x1, 0, sc.z - 0.2, sc.x1 + 0.3, sc.y1, sc.z + 0.2)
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
