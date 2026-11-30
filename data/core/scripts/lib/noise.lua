-- Seeded, tileable value noise for texture generators. Same seed -> same output on every platform.
local noise = {}

function noise.rng(seed)
  local s = seed % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return function()
    s = s * 16807 % 2147483647
    return (s - 1) / 2147483646
  end
end

-- Lattice of random values, wrapping every `period` cells so textures tile.
function noise.lattice(seed, period)
  local r, g = noise.rng(seed), {}
  for i = 0, period * period - 1 do g[i] = r() end
  return function(x, y)
    return g[(y % period) * period + (x % period)]
  end
end

local function smooth(t) return t * t * (3 - 2 * t) end

-- Smooth value noise in 0..1 at (x, y) for a lattice with `period` cells per tile.
function noise.value(lat, x, y)
  local xi, yi = math.floor(x), math.floor(y)
  local fx, fy = smooth(x - xi), smooth(y - yi)
  local a, b = lat(xi, yi), lat(xi + 1, yi)
  local c, d = lat(xi, yi + 1), lat(xi + 1, yi + 1)
  return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
end

-- Fractal sum of octaves; u, v in 0..1 over the tile.
function noise.fbm(seed, period, octaves)
  local lats = {}
  for o = 1, octaves do lats[o] = noise.lattice(seed + o * 101, period * 2 ^ (o - 1)) end
  return function(u, v)
    local sum, amp, total = 0, 1, 0
    for o = 1, octaves do
      local p = period * 2 ^ (o - 1)
      sum = sum + noise.value(lats[o], u * p, v * p) * amp
      total = total + amp
      amp = amp * 0.5
    end
    return sum / total
  end
end

return noise
