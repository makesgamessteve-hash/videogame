-- A bot pilot for Starwing Patrol: it turns toward the nearest enemy using the ship's own axes,
-- fires when the enemy is in the crosshair, and launches missiles once a target is locked.
local bot = {}

local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function len(a) return math.sqrt(dot(a, a)) end

function bot.new() return { toggle = false, losses = 0, was_over = false } end

function bot.done(st, m) return m:global("state") == "end" end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= "fly" then
    if state == "over" and not st.was_over then st.losses = st.losses + 1 end
    st.was_over = state == "over"
    pad[5] = st.toggle
    return pad
  end
  st.was_over = false
  local me = m:global("me")
  local generators = 0
  for _, s in ipairs(m:global("ships")) do
    if s.alive and s.kind == "generator" then generators = generators + 1 end
  end
  local target, best = nil, math.huge
  for _, s in ipairs(m:global("ships")) do
    local enemy = s.kind ~= "freighter" and s.kind ~= "rock" and s.kind ~= "carrier"
    if s.alive and enemy and not (s.kind == "core" and generators > 0) then
      local d = len(sub(s.pos, me.pos))
      if s.kind == "bomber" then d = d * 0.5 end -- bombers hurt the convoy: deal with them first
      if d < best then target, best = s, d end
    end
  end
  if not target then return pad end
  local d = sub(target.pos, me.pos)
  local dist = len(d)
  local x, y, z = dot(d, me.r) / dist, dot(d, me.u) / dist, dot(d, me.f) / dist
  if z < 0.2 then
    pad[2] = true                          -- behind us: turn around
  else
    if x > 0.02 then pad[2] = true elseif x < -0.02 then pad[1] = true end
    if y > 0.02 then pad[3] = true elseif y < -0.02 then pad[4] = true end
  end
  pad[5] = z > 0.995 and dist < 120
  pad[6] = m:global("lock_time") > 40 and st.toggle
  pad[7] = dist < 25                        -- slow down when close
  pad[8] = dist > 70
  return pad
end

return bot
