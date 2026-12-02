-- A bot for Turbo Horizon: full throttle on the straights, a free lane away from rivals ahead,
-- the inside line through bends, and it lifts off when a sharp bend would carry it wide.
local bot = {}
local SEGL, MAXSPEED = 200, 130

function bot.new() return { toggle = false, race = -1, curve = nil, timeups = 0, was_up = false, lane = 0 } end
function bot.done(st, m) local s = m:global("state"); return s == 6 or s == 7 end

local function gap(a, b, len)
  local d = b - a
  if d > len / 2 then d = d - len end
  if d < -len / 2 then d = d + len end
  return d
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state == 8 and not st.was_up then st.timeups = st.timeups + 1 end
  st.was_up = state == 8
  if state ~= 3 then
    pad[5] = st.toggle
    return pad
  end
  local race = m:global("race")
  if race ~= st.race then st.race, st.curve = race, m:global("seg_curve") end
  local pz, px, tlen, nseg = m:global("pz"), m:global("px"), m:global("tlen"), m:global("nseg")
  local pct = m:global("speed") / MAXSPEED
  local seg = math.floor(pz / SEGL) % nseg
  local curve = st.curve[seg + 1]
  local soon = st.curve[(seg + 25) % nseg + 1]
  -- the inside of the bend ahead, unless a rival sits there
  local want = 0
  if math.abs(soon) >= 2 then want = soon > 0 and 0.55 or -0.55 end
  local best, cost = st.lane, math.huge
  for _, lane in ipairs({ want, 0, -0.55, 0.55 }) do
    local c = math.abs(lane - want) * 0.6 + (lane == st.lane and 0 or 0.2)
    for _, car in ipairs(m:global("cars")) do
      local d = gap(pz, car.z, tlen)
      if d > -SEGL * 0.5 and d < SEGL * 9 and math.abs(car.x - lane) < 0.4 then c = c + 10 - d / SEGL end
    end
    if c < cost then best, cost = lane, c end
  end
  st.lane = best
  if px < best - 0.04 then pad[2] = true elseif px > best + 0.04 then pad[1] = true end
  -- lift off (or brake) when the bend pushes harder than the wheels can hold and we are already wide
  local hold = math.abs(curve) > 0 and 1 / (0.3 * math.abs(curve)) or 9
  local outward = (curve > 0 and px < 0.2) or (curve < 0 and px > -0.2)
  local inside = (curve > 0 and px > 0.3) or (curve < 0 and px < -0.3)
  pad[5] = true
  if pct > hold + (inside and 0.3 or 0.1) then pad[5] = false end
  if math.abs(soon) > 3 and pct > 1 / (0.3 * math.abs(soon)) + 0.3 then pad[5] = false end
  if outward and math.abs(px) > 0.85 and pct > hold then pad[5], pad[6] = false, true end
  return pad
end

return bot
