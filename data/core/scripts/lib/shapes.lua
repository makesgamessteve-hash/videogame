-- Procedural mesh building: accumulate boxes, cylinders and quads, then build one engine mesh.
-- UVs are in world units divided by `tile`, so tileable textures keep their pixel size.
local shapes = {}
local Builder = {}
Builder.__index = Builder

function shapes.builder(tile)
  return setmetatable({ v = {}, i = {}, n = 0, tile = tile or 1 }, Builder)
end

-- One quad from 4 corners (counter-clockwise seen from the front) with normal n.
function Builder:quad(p1, p2, p3, p4, n, uv)
  uv = uv or { 0, 0, 1, 0, 1, 1, 0, 1 }
  local v, base = self.v, self.n
  for k, p in ipairs({ p1, p2, p3, p4 }) do
    local o = #v
    v[o + 1], v[o + 2], v[o + 3] = p[1], p[2], p[3]
    v[o + 4], v[o + 5], v[o + 6] = n[1], n[2], n[3]
    v[o + 7], v[o + 8] = uv[k * 2 - 1], uv[k * 2]
  end
  local i = self.i
  for _, k in ipairs({ 0, 1, 2, 0, 2, 3 }) do i[#i + 1] = base + k end
  self.n = base + 4
  return self
end

-- Axis-aligned box; `skip` lists faces to leave out ("top", "bottom", "north", ...).
function Builder:box(x0, y0, z0, x1, y1, z1, skip)
  skip = skip or {}
  local t = self.tile
  local function uv(a0, b0, a1, b1) return { a0 / t, b0 / t, a1 / t, b0 / t, a1 / t, b1 / t, a0 / t, b1 / t } end
  local faces = {
    top    = { { x0, y1, z1 }, { x1, y1, z1 }, { x1, y1, z0 }, { x0, y1, z0 }, { 0, 1, 0 }, uv(x0, z1, x1, z0) },
    bottom = { { x0, y0, z0 }, { x1, y0, z0 }, { x1, y0, z1 }, { x0, y0, z1 }, { 0, -1, 0 }, uv(x0, z0, x1, z1) },
    south  = { { x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, z1 }, { x0, y1, z1 }, { 0, 0, 1 }, uv(x0, -y0, x1, -y1) },
    north  = { { x1, y0, z0 }, { x0, y0, z0 }, { x0, y1, z0 }, { x1, y1, z0 }, { 0, 0, -1 }, uv(-x1, -y0, -x0, -y1) },
    east   = { { x1, y0, z1 }, { x1, y0, z0 }, { x1, y1, z0 }, { x1, y1, z1 }, { 1, 0, 0 }, uv(-z1, -y0, -z0, -y1) },
    west   = { { x0, y0, z0 }, { x0, y0, z1 }, { x0, y1, z1 }, { x0, y1, z0 }, { -1, 0, 0 }, uv(z0, -y0, z1, -y1) },
  }
  for _, name in ipairs({ "top", "bottom", "south", "north", "east", "west" }) do
    local skipped = false
    for _, s in ipairs(skip) do skipped = skipped or s == name end
    if not skipped then
      local f = faces[name]
      self:quad(f[1], f[2], f[3], f[4], f[5], f[6])
    end
  end
  return self
end

-- Vertical cylinder (side + caps) around (cx, cz).
function Builder:cylinder(cx, cz, r, y0, y1, segments)
  segments = segments or 12
  local t = self.tile
  for s = 0, segments - 1 do
    local a0, a1 = s / segments * 2 * math.pi, (s + 1) / segments * 2 * math.pi
    local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
    local u0, u1 = s / segments * 2 * math.pi * r / t, (s + 1) / segments * 2 * math.pi * r / t
    local nm = { math.cos((a0 + a1) / 2), 0, math.sin((a0 + a1) / 2) }
    self:quad({ cx + c1 * r, y0, cz + s1 * r }, { cx + c0 * r, y0, cz + s0 * r },
              { cx + c0 * r, y1, cz + s0 * r }, { cx + c1 * r, y1, cz + s1 * r }, nm,
              { u1, -y0 / t, u0, -y0 / t, u0, -y1 / t, u1, -y1 / t })
    -- caps as thin triangles collapsed into quads (centre used twice)
    self:quad({ cx, y1, cz }, { cx + c1 * r, y1, cz + s1 * r }, { cx + c0 * r, y1, cz + s0 * r }, { cx, y1, cz }, { 0, 1, 0 })
    self:quad({ cx, y0, cz }, { cx + c0 * r, y0, cz + s0 * r }, { cx + c1 * r, y0, cz + s1 * r }, { cx, y0, cz }, { 0, -1, 0 })
  end
  return self
end

function Builder:build()
  return bs.mesh_build(self.v, self.i)
end

-- Unit quad for sprites: x -0.5..0.5, y 0..1, facing +z.
function shapes.sprite_quad()
  return shapes.builder():quad({ -0.5, 0, 0 }, { 0.5, 0, 0 }, { 0.5, 1, 0 }, { -0.5, 1, 0 }, { 0, 0, 1 },
    { 0, 1, 1, 1, 1, 0, 0, 0 }):build()
end

return shapes
