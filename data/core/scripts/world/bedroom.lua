-- The bedroom, built procedurally. Units are metres; the room spans x 0..4, z 0..3.5, y 0..2.6.
-- `parts` are axis-aligned boxes grouped by material: they are both what you see and (unless
-- `solid = false`) what you bump into. Interactive boxes name what happens on "interact".
local shapes = require("lib.shapes")

local room = { spawn = { x = 2.0, y = 0, z = 2.6, yaw = 0 } }

local function B(x0, y0, z0, x1, y1, z1, extra)
  local b = { min = { x = x0, y = y0, z = z0 }, max = { x = x1, y = y1, z = z1 } }
  for k, v in pairs(extra or {}) do b[k] = v end
  return b
end

-- material -> texture file and surface properties
room.materials = {
  floor   = { tex = "textures/wood_floor.png", tile = 1.0, rough = 0.55 },
  wall    = { tex = "textures/wallpaper.png", tile = 0.8, rough = 0.9 },
  ceiling = { tex = "textures/plaster.png", tile = 1.0, rough = 0.95 },
  wood    = { tex = "textures/wood.png", tile = 0.6, rough = 0.6 },
  quilt   = { tex = "textures/quilt.png", tile = 0.8, rough = 1.0 },
  door    = { tex = "textures/wood.png", tile = 0.5, rough = 0.7, color = { 0.8, 0.65, 0.5 } },
  sheet   = { color = { 0.92, 0.92, 0.88 }, rough = 0.9 },
  carpet  = { tex = "textures/carpet.png", tile = 1.6, rough = 1.0 },
  books   = { tex = "textures/books.png", tile = 0.6, rough = 0.8 },
  metal   = { tex = "textures/metal.png", tile = 0.3, rough = 0.35, metal = 0.9 },
  plastic = { color = { 0.86, 0.83, 0.74 }, rough = 0.5 },
  bulb    = { color = { 1.0, 0.85, 0.6 }, emissive = 6, unlit = true },
  wax     = { color = { 0.95, 0.9, 0.8 }, emissive = 0.15, rough = 0.6 },
}

room.parts = {
  floor = { B(-0.2, -0.2, -0.2, 4.2, 0, 3.7) },
  ceiling = { B(-0.2, 2.6, -0.2, 4.2, 2.8, 3.7) },
  wall = {
    B(-0.2, 0, -0.2, 4.2, 2.6, 0), B(-0.2, 0, 3.5, 4.2, 2.6, 3.7), B(-0.2, 0, 0, 0, 2.6, 3.5),
    -- east wall with a window opening (z 0.6..1.6, y 1.0..2.0)
    B(4.0, 0, 0, 4.2, 1.0, 3.5), B(4.0, 2.0, 0, 4.2, 2.6, 3.5), B(4.0, 1.0, 0, 4.2, 2.0, 0.6), B(4.0, 1.0, 1.6, 4.2, 2.0, 3.5),
  },
  wood = {
    B(1.3, 0.72, 0, 2.7, 0.76, 0.7),                                            -- desk top
    B(1.33, 0, 0.03, 1.38, 0.72, 0.08), B(2.62, 0, 0.03, 2.67, 0.72, 0.08),   -- desk legs
    B(1.33, 0, 0.62, 1.38, 0.72, 0.67), B(2.62, 0, 0.62, 2.67, 0.72, 0.67),
    B(2.9, 0, 1.6, 4.0, 0.3, 3.5),                                             -- bed frame
    B(2.9, 0.3, 3.4, 4.0, 0.9, 3.5),                                           -- headboard
    B(0, 0, 0.6, 0.35, 0.03, 1.8), B(0, 0.95, 0.6, 0.35, 0.98, 1.8),           -- shelf boards
    B(0, 1.5, 0.6, 0.35, 1.53, 1.8), B(0, 1.9, 0.6, 0.35, 1.93, 1.8),
    B(0, 0, 0.6, 0.35, 1.93, 0.63), B(0, 0, 1.77, 0.35, 1.93, 1.8),
    B(4.0, 0.98, 0.58, 4.25, 1.02, 1.62, { solid = false }),                   -- window sill
    B(0.7, 0, 0.9, 1.1, 0.42, 1.3), B(0.7, 0.42, 1.25, 1.1, 0.85, 1.3),       -- chair
  },
  sheet = { B(2.95, 0.3, 1.65, 3.95, 0.45, 3.4), B(3.1, 0.45, 3.05, 3.8, 0.55, 3.35, { solid = false }) },
  quilt = { B(2.93, 0.44, 1.63, 3.97, 0.5, 2.9, { solid = false }) },
  carpet = { B(1.2, 0, 1.4, 2.8, 0.01, 2.9, { solid = false }) },
  books = { B(0.03, 0.98, 0.65, 0.33, 1.3, 1.75), B(0.03, 0.03, 0.65, 0.33, 0.35, 1.2) },
  plastic = { B(1.62, 0.76, 0.08, 2.38, 1.32, 0.52), B(1.7, 0.76, 0.52, 2.3, 0.79, 0.68) },
  metal = { B(1.42, 0.76, 0.1, 1.46, 1.35, 0.14, { solid = false }), B(1.35, 1.32, 0.05, 1.55, 1.42, 0.25, { solid = false }) },
  bulb = { B(1.41, 1.3, 0.11, 1.49, 1.33, 0.19, { solid = false, no_shadow = true }) },
  wax = { B(0.12, 1.53, 1.5, 0.2, 1.66, 1.58, { solid = false }) },
  door = { B(0.5, 0, 3.44, 1.4, 2.1, 3.5) },
}

-- What you can interact with (invisible, slightly bigger than the visible object).
room.interactive = {
  B(1.6, 0.76, 0.05, 2.4, 1.35, 0.7, { id = "kite", interact = "kite", prompt = "prompt.use_kite" }),
  B(0, 0.95, 0.6, 0.4, 1.35, 1.8, { id = "books", interact = "books", prompt = "prompt.read_books" }),
  B(2.9, 0, 1.6, 4.0, 0.55, 3.5, { id = "bed", interact = "bed", prompt = "prompt.sleep" }),
  B(0.45, 0, 3.3, 1.45, 2.1, 3.5, { id = "door", interact = "door", prompt = "prompt.door" }),
}

room.lights = {
  { x = 1.45, y = 1.25, z = 0.15, color = { 1.6, 1.2, 0.75 }, range = 4.5, shadow = true },   -- desk lamp
  { x = 2.0, y = 1.05, z = 0.8, color = { 0.15, 0.6, 0.38 }, range = 1.6 },                   -- KITE screen glow
  { x = 0.16, y = 1.75, z = 1.54, color = { 1.4, 0.7, 0.25 }, range = 2.5, flicker = true },  -- candle
}
room.screen = { x0 = 1.7, y0 = 0.84, x1 = 2.3, y1 = 1.26, z = 0.525 } -- the KITE-16 monitor glass
room.candle = { x = 0.16, y = 1.67, z = 1.54 }
room.cat = { x = 3.5, y = 0.5, z = 2.3, size = 0.45 }
room.robot = { x = 0.18, y = 1.53, z = 0.95, scale = 0.025 }

-- Collision list: every solid part plus the interactive volumes (for look-at tests).
function room.colliders()
  local out = {}
  for _, list in pairs(room.parts) do
    for _, b in ipairs(list) do
      if b.solid ~= false then out[#out + 1] = b end
    end
  end
  table.sort(out, function(a, b) return a.min.x + a.min.y * 7 + a.min.z * 13 < b.min.x + b.min.y * 7 + b.min.z * 13 end)
  return out
end

-- The monitor glass as a quad whose texture shows the KITE screen (v = 0 at the top).
function room.screen_mesh()
  local s = room.screen
  return shapes.builder():quad({ s.x0, s.y0, s.z }, { s.x1, s.y0, s.z }, { s.x1, s.y1, s.z }, { s.x0, s.y1, s.z },
    { 0, 0, 1 }, { 0, 1, 1, 1, 1, 0, 0, 0 }):build()
end

-- Build one mesh per material. Returns a list of {mesh, opts} ready for bs.draw.
function room.build()
  local out = {}
  local names = {}
  for name in pairs(room.parts) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local m = room.materials[name]
    local b = shapes.builder(m.tile or 1)
    local shadow = true
    for _, box in ipairs(room.parts[name]) do
      b:box(box.min.x, box.min.y, box.min.z, box.max.x, box.max.y, box.max.z)
      if box.no_shadow then shadow = false end
    end
    local tex = m.tex and assert(bs.texture(m.tex), m.tex)
    out[#out + 1] = { mesh = b:build(), opts = {
      tex = tex, color = m.color, rough = m.rough, metal = m.metal, emissive = m.emissive,
      unlit = m.unlit, no_shadow = not shadow } }
  end
  return out
end

return room
