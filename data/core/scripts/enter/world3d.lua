-- Turns a cartridge level into a 3D world: wall tiles become walls (textured with the cart's own
-- pixel-art sprites), floors become floors, and special tiles become lights, water and the exit.
local shapes = require("lib.shapes")

local world3d = { S = 1.25, WALL = 2 } -- metres per tile, wall height in tiles

-- UV rectangle of sprite cell `n` in a sheet with `rows` rows of 16-pixel cells.
function world3d.cell_uv(n, rows)
  local c, r = n % 8, n // 8
  local e = 0.002 -- stay inside the cell so neighbouring sprites never bleed in
  return { c / 8 + e, r / rows + e, (c + 1) / 8 - e, (r + 1) / rows - e }
end

local function face(b, p1, p2, p3, p4, n, uv)
  b:quad(p1, p2, p3, p4, n, { uv[1], uv[4], uv[3], uv[4], uv[3], uv[2], uv[1], uv[2] })
end

-- Tile (tx, ty) of the level covers x tx*S..(tx+1)*S and z ty*S..(ty+1)*S.
function world3d.build(c, rows, sheet)
  local S, H = world3d.S, world3d.WALL * world3d.S
  local _, h = bs.texture_size(sheet)
  local sheet_rows = math.max(1, h // 16)
  local tiles = c.info.tiles or {}
  local floor_info = tiles["."] or { sprite = 0 }
  local b = shapes.builder()
  local out = { lights = {}, water = {}, exits = {}, width = 0, height = #rows }
  local function solid(tx, ty)
    local row = rows[ty + 1]
    if not row or tx < 0 or tx >= #row then return true end
    local t = tiles[row:sub(tx + 1, tx + 1)]
    return t == nil or t.solid == true
  end
  for ty, row in ipairs(rows) do
    out.width = math.max(out.width, #row)
    for tx = 0, #row - 1 do
      local ch = row:sub(tx + 1, tx + 1)
      local info = tiles[ch] or { solid = true, sprite = 0 }
      local x0, z0, x1, z1 = tx * S, (ty - 1) * S, (tx + 1) * S, ty * S
      local uv = world3d.cell_uv(info.sprite or 0, sheet_rows)
      if info.water then
        out.water[#out.water + 1] = { x0, z0, x1, z1 }
        face(b, { x0, -0.4, z1 }, { x1, -0.4, z1 }, { x1, -0.4, z0 }, { x0, -0.4, z0 }, { 0, 1, 0 }, uv)
      elseif info.solid then
        -- walls: only faces that border an open tile, stacked WALL tiles high
        for level = 0, world3d.WALL - 1 do
          local y0, y1 = level * S, (level + 1) * S
          if not solid(tx, ty - 2) then face(b, { x1, y0, z0 }, { x0, y0, z0 }, { x0, y1, z0 }, { x1, y1, z0 }, { 0, 0, -1 }, uv) end
          if not solid(tx, ty) then face(b, { x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, z1 }, { x0, y1, z1 }, { 0, 0, 1 }, uv) end
          if not solid(tx - 1, ty - 1) then face(b, { x0, y0, z0 }, { x0, y0, z1 }, { x0, y1, z1 }, { x0, y1, z0 }, { -1, 0, 0 }, uv) end
          if not solid(tx + 1, ty - 1) then face(b, { x1, y0, z1 }, { x1, y0, z0 }, { x1, y1, z0 }, { x1, y1, z1 }, { 1, 0, 0 }, uv) end
        end
        face(b, { x0, H, z1 }, { x1, H, z1 }, { x1, H, z0 }, { x0, H, z0 }, { 0, 1, 0 }, uv)
        if info.light then
          out.lights[#out.lights + 1] = { x = (x0 + x1) / 2, y = H * 0.6, z = (z0 + z1) / 2 }
        end
      else
        local fuv = info.sprite and uv or world3d.cell_uv(floor_info.sprite or 0, sheet_rows)
        face(b, { x0, 0, z1 }, { x1, 0, z1 }, { x1, 0, z0 }, { x0, 0, z0 }, { 0, 1, 0 }, fuv)
        if info.exit then out.exits[#out.exits + 1] = { x = (x0 + x1) / 2, z = (z0 + z1) / 2 } end
      end
    end
  end
  out.mesh = b:build()
  return out
end

-- Cart pixels -> world metres (centre of the 16x16 thing).
function world3d.to_world(px, py)
  return (px + 8) / 16 * world3d.S, (py + 8) / 16 * world3d.S
end

return world3d
