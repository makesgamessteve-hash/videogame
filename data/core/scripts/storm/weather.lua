-- The magic storm: colourful branching lightning, flashes, thunder and rain.
local weather = { bolts = {}, flash = 0, timer = 1, hue = 0 }

local COLORS = { { 1.0, 0.3, 0.9 }, { 0.3, 0.9, 1.0 }, { 0.5, 1.0, 0.4 }, { 1.0, 0.8, 0.3 }, { 0.6, 0.5, 1.0 } }

function weather.reset(seed)
  weather.bolts, weather.flash, weather.timer, weather.hue = {}, 0, 1, 0
  weather.seed = seed or 1
end

local function rnd()
  weather.seed = (weather.seed * 1103515245 + 12345) % 2147483648
  return weather.seed / 2147483648
end

-- A jagged path from the clouds down to (x, z).
function weather.bolt(x, z)
  weather.hue = weather.hue % #COLORS + 1
  local pts, px, pz = {}, x + (rnd() - 0.5) * 6, z + (rnd() - 0.5) * 6
  for i = 0, 12 do
    local t = i / 12
    pts[#pts + 1] = { px + (x - px) * t + (rnd() - 0.5) * 1.2, 30 * (1 - t), pz + (z - pz) * t + (rnd() - 0.5) * 1.2 }
  end
  weather.bolts[#weather.bolts + 1] = { pts = pts, life = 0.35, color = COLORS[weather.hue], x = x, z = z }
  weather.flash = 1
  bs.tone({ wave = "noise", freq = 60 + rnd() * 40, dur = 0.9, vol = 0.45, a = 0.05, d = 0.4, s = 0.5, r = 1.0 })
end

function weather.update(dt, cx, cz)
  weather.timer = weather.timer - dt
  if weather.timer <= 0 then
    weather.timer = 1.5 + rnd() * 2.5
    weather.bolt(cx + (rnd() - 0.5) * 40, cz + (rnd() - 0.5) * 40)
  end
  for i = #weather.bolts, 1, -1 do
    local b = weather.bolts[i]
    b.life = b.life - dt
    if b.life <= 0 then table.remove(weather.bolts, i) end
  end
  weather.flash = math.max(0, weather.flash - dt * 3)
  bs.emit("rain", cx + (rnd() - 0.5) * 16, 8, cz + (rnd() - 0.5) * 16, 6, 6)
end

function weather.draw(cube)
  local c = weather.bolts[#weather.bolts] and weather.bolts[#weather.bolts].color or COLORS[1]
  local f = weather.flash * require("settings").flash()
  bs.light(-0.3, -1, -0.2, (0.2 + c[1] * 3 * f), (0.2 + c[2] * 3 * f), (0.3 + c[3] * 3 * f), 0.05 + 0.1 * f, 0.05 + 0.08 * f, 0.1 + 0.15 * f)
  for _, b in ipairs(weather.bolts) do
    for i = 1, #b.pts - 1 do
      local p, q = b.pts[i], b.pts[i + 1]
      bs.draw(cube, { x = (p[1] + q[1]) / 2, y = (p[2] + q[2]) / 2, z = (p[3] + q[3]) / 2, sx = 0.12, sy = 2.6, sz = 0.12,
                      color = b.color, unlit = true, emissive = 6, no_shadow = true })
    end
    bs.point_light(b.x, 2, b.z, b.color[1] * 4, b.color[2] * 4, b.color[3] * 4, 14)
  end
end

return weather
