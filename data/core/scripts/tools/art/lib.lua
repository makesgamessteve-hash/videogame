-- Helpers for the genre carts' pixel art. A sheet is 8 cells wide; every cell is 16x16 pixels. Art is
-- written as text (one letter per pixel, looked up in a key of KITE-32 colour numbers) or as a
-- function (x, y) -> colour number, which is handy for walls and floors. -1 means transparent.
local lib = {}

-- The KITE-32 palette (same numbers as on the machine).
lib.PALETTE = {
  0x000000, 0x1D2B53, 0x7E2553, 0x008751, 0xAB5236, 0x5F574F, 0xC2C3C7, 0xFFF1E8,
  0xFF004D, 0xFFA300, 0xFFEC27, 0x00E436, 0x29ADFF, 0x83769C, 0xFF77A8, 0xFFCCAA,
  0x291814, 0x111D35, 0x422136, 0x125359, 0x742F29, 0x49333B, 0xA28879, 0xF3EF7D,
  0xBE1250, 0xFF6C24, 0xA8E72E, 0x00B543, 0x065AB5, 0x754665, 0xFF6E59, 0xFF9D81,
  0x0A0A0A, 0x202020, 0x383838, 0x505050, 0x6E6E6E, 0x8C8C8C, 0xB4B4B4, 0xDCDCDC,
  0x3B2219, 0x6B3E2E, 0xA86F4C, 0xE0AC7E, 0x0F2A12, 0x1E4D2B, 0x3E7A3A, 0x76B041,
  0x0B1633, 0x1B3A6B, 0x2F6DB5, 0x7EC8F2, 0x3A0B0B, 0x7A1414, 0xB52A1E, 0x6B4A2B,
  0x8A5A12, 0xC98A1B, 0xF2C14E, 0xFFE79A, 0x2A1640, 0x5B2C83, 0x1E6B6B, 0x48C9B0,
}

-- Small deterministic noise for textures: a value 0..1 per (x, y, seed).
function lib.hash(x, y, seed)
  local h = (x * 374761393 + y * 668265263 + (seed or 0) * 2246822519) % 4294967296
  h = ((h ~ (h >> 13)) * 1274126177) % 4294967296
  return (h ~ (h >> 16)) % 1000 / 1000
end

-- A sprite from text rows (each exactly 16 * size letters) and a key {letter = colour}.
function lib.text(rows, key, size)
  size = size or 1
  local n = 16 * size
  assert(#rows == n, "art needs " .. n .. " rows, got " .. #rows)
  for i, r in ipairs(rows) do assert(#r == n, "art row " .. i .. " has " .. #r .. " letters: " .. r) end
  return { size = size, at = function(x, y)
    local ch = rows[y + 1]:sub(x + 1, x + 1)
    local c = key[ch]
    assert(c, "art letter '" .. ch .. "' is not in the key")
    return c
  end }
end

-- A sprite drawn by a function (x, y) -> colour.
function lib.fn(f, size) return { size = size or 1, at = f } end

-- Draw sprites into a sheet texture: placements = { [cell] = sprite, ... }.
function lib.sheet(rows, placements)
  local t = bs.texture_new(128, 16 * rows)
  for cell, s in pairs(placements) do
    local ox, oy, n = cell % 8 * 16, cell // 8 * 16, 16 * s.size
    assert(cell % 8 + s.size <= 8 and cell // 8 + s.size <= rows, "sprite at cell " .. cell .. " does not fit")
    for y = 0, n - 1 do
      for x = 0, n - 1 do
        local c = s.at(x, y)
        if c >= 0 then bs.texture_set(t, ox + x, oy + y, lib.PALETTE[c + 1] << 8 | 0xFF) end
      end
    end
  end
  return t
end

return lib
