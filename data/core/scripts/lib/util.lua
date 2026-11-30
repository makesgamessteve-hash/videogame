-- Small helpers shared by all scripts.
local util = {}

-- Pack 0..255 colour channels into the engine's 0xRRGGBBAA integer.
function util.rgba(r, g, b, a)
  return (r << 24) | (g << 16) | (b << 8) | (a or 255)
end

-- Split text into lines of at most `width` characters (at spaces).
function util.wrap(text, width)
  local lines, line = {}, ""
  for word in text:gmatch("%S+") do
    if #line > 0 and #line + 1 + #word > width then lines[#lines + 1], line = line, word
    else line = #line > 0 and line .. " " .. word or word end
  end
  if #line > 0 then lines[#lines + 1] = line end
  return lines
end

function util.clamp(x, lo, hi)
  return x < lo and lo or (x > hi and hi or x)
end

function util.lerp(a, b, t)
  return a + (b - a) * t
end

-- Ray (origin o, direction d) against an axis-aligned box; returns the hit distance or nil.
function util.ray_box(o, d, min, max)
  local tmin, tmax = -math.huge, math.huge
  for _, a in ipairs({ "x", "y", "z" }) do
    if d[a] == 0 then
      if o[a] < min[a] or o[a] > max[a] then return nil end
    else
      local t1, t2 = (min[a] - o[a]) / d[a], (max[a] - o[a]) / d[a]
      if t1 > t2 then t1, t2 = t2, t1 end
      tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
      if tmin > tmax then return nil end
    end
  end
  if tmax < 0 then return nil end
  return math.max(tmin, 0)
end

return util
