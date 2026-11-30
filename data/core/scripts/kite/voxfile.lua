-- Voxel models in Lua for the voxel editor: read and write MagicaVoxel .vox files, and turn a
-- sprite into a model. A model is {size = n, frames = {cells, ...}} where cells maps
-- x + n*(y + n*z) to a KITE palette index (0..31). Files use the KITE colours as palette 1..32.
local gvox = require("tools.gen.voxels")
local ui = require("kite.ui")

local voxfile = {}

local KITE_RGB = ui.palette

-- nearest KITE colour for an RGB triple (library models use their own palettes)
local function nearest(r, g, b)
  local best, bi = math.huge, 0
  for i, c in ipairs(KITE_RGB) do
    local dr, dg, db = r - (c >> 16 & 255), g - (c >> 8 & 255), b - (c & 255)
    local d = dr * dr + dg * dg + db * db
    if d < best then best, bi = d, i - 1 end
  end
  return bi
end

function voxfile.parse(bytes)
  if type(bytes) ~= "string" or bytes:sub(1, 4) ~= "VOX " then return nil, "not a .vox file" end
  local pos, sizes, lists, rgba = 9, {}, {}, nil
  local function chunk(at)
    if at + 11 > #bytes then return nil end
    local id, n, m = bytes:sub(at, at + 3), string.unpack("<I4I4", bytes, at + 4)
    return id, n, m, at + 12
  end
  local id, n, m, body = chunk(pos)
  if id ~= "MAIN" then return nil, "no MAIN chunk" end
  pos = body + n
  local stop = pos + m
  while pos < stop do
    id, n, m, body = chunk(pos)
    if not id then return nil, "broken chunk" end
    if id == "SIZE" then sizes[#sizes + 1] = { string.unpack("<I4I4I4", bytes, body) }
    elseif id == "XYZI" then
      local count = string.unpack("<I4", bytes, body)
      local list = {}
      for i = 0, count - 1 do list[#list + 1] = { string.unpack("BBBB", bytes, body + 4 + i * 4) } end
      lists[#lists + 1] = list
    elseif id == "RGBA" then
      rgba = {}
      for i = 0, 255 do rgba[i + 1] = { string.unpack("BBB", bytes, body + i * 4) } end
    end
    pos = body + n + m
  end
  if #sizes == 0 then return nil, "no model in the file" end
  local size = math.max(sizes[1][1], sizes[1][2], sizes[1][3])
  if size > 32 then return nil, "models can be at most 32 voxels" end
  local model = { size = size, frames = {} }
  for f, list in ipairs(lists) do
    local cells = {}
    for _, v in ipairs(list) do
      local ci = v[4]
      local c = (rgba and rgba[ci]) and nearest(rgba[ci][1], rgba[ci][2], rgba[ci][3]) or (ci - 1) % 32
      cells[v[1] + size * (v[2] + size * v[3])] = c
    end
    model.frames[f] = cells
  end
  return model
end

function voxfile.encode(model)
  local n = model.size
  local frames = {}
  for f, cells in ipairs(model.frames) do
    local list = {}
    for key, c in pairs(cells) do list[#list + 1] = { key % n, (key // n) % n, key // (n * n), c + 1 } end
    table.sort(list, function(a, b) return a[3] * 4096 + a[2] * 64 + a[1] < b[3] * 4096 + b[2] * 64 + b[1] end)
    frames[f] = list
  end
  return gvox.file(n, n, n, frames, gvox.kite_palette(KITE_RGB))
end

-- A frame extruded from one 16x16 cell of a sprite sheet texture.
function voxfile.extrude(sheet, cell)
  local grid = {}
  local ox, oy = (cell % 8) * 16, (cell // 8) * 16
  for y = 0, 15 do
    grid[y] = {}
    for x = 0, 15 do
      local px = bs.texture_get(sheet, ox + x, oy + y)
      grid[y][x] = (px & 255) < 128 and -1 or nearest(px >> 24 & 255, px >> 16 & 255, px >> 8 & 255)
    end
  end
  local cells = {}
  for _, v in ipairs(gvox.extrude_frame(grid)) do cells[v[1] + 16 * (v[2] + 16 * v[3])] = v[4] - 1 end
  return cells
end

function voxfile.new(size) return { size = size or 16, frames = { {} } } end

return voxfile
