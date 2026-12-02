-- A bot for Iron Mercs: it clicks with the mouse like a player. Each merc shoots the target with the
-- best odds; if it has none, it walks toward the nearest enemy (keeping 2 AP for a shot) and tries again.
local bot = {}

-- app_world: { tag, phase, mission, rows, units, cx, cy, picked, seed, timer, fx, msg, won, reach }
-- a unit: { tag, x, y, hp, ap, kind, number } (kind 0-3 mercs, 4-6 enemies)
function bot.new() return { down = false, losses = 0, was = -1, tries = {}, last_ap = nil } end
function bot.done(st, m) local w = m:global("app_world"); return w ~= nil and w[2] == 6 end

local function alive(u) return u[4] > 0 end
local function mine(u) return u[6] < 4 end

local function sees(rows, a, b)
  local dx, dy = b[2] - a[2], b[3] - a[3]
  local n = math.max(math.abs(dx), math.abs(dy))
  for i = 1, n - 1 do
    local x, y = a[2] + math.floor(dx * i / n + 0.5), a[3] + math.floor(dy * i / n + 0.5)
    if rows[y + 1][x + 1] == "#" then return false end
  end
  return true
end

local function target_for(rows, a, units)
  local best, bd = nil, math.huge
  for _, e in ipairs(units) do
    local d = math.max(math.abs(e[2] - a[2]), math.abs(e[3] - a[3]))
    if alive(e) and not mine(e) and d <= 9 and d < bd and sees(rows, a, e) then best, bd = e, d end
  end
  return best
end

-- walking distance from (gx, gy) to every open place: dist[y * 32 + x]
local function flood(rows, gx, gy)
  local dist, queue, head = { [gy * 32 + gx] = 0 }, { { gx, gy } }, 1
  while head <= #queue do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local c = rows[ny + 1] and rows[ny + 1][nx + 1]
      if c and c ~= "#" and c ~= "c" and c ~= "s" and c ~= "~" and not dist[ny * 32 + nx] then
        dist[ny * 32 + nx] = dist[y * 32 + x] + 1
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
  return dist
end

local function click(st, m, x, y)
  m:mouse(x * 16 + 8, y * 16 + 8, true)
  st.down = true
end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  if st.down then -- let go of the mouse button between clicks
    m:mouse(0, 0, false)
    st.down = false
    return pad
  end
  local w = m:global("app_world")
  if not w then return pad end
  local ph, rows, units, sel, reach = w[2], w[4], w[5] or {}, w[8], w[14] or {}
  if ph == 5 and st.was ~= 5 then st.losses = st.losses + 1 end
  if ph == 2 and st.was ~= 2 then st.tries = {} end -- a new turn
  st.was = ph
  if ph == 3 then return pad end
  if ph ~= 2 then
    pad[5] = true
    st.down = true -- reuse the release frame so A is pressed, not held
    return pad
  end
  local a
  for _, u in ipairs(units) do if u[7] == sel and alive(u) then a = u end end
  if not a then
    for _, u in ipairs(units) do
      if alive(u) and mine(u) and u[5] > 0 and (st.tries[u[7]] or 0) < 6 then
        click(st, m, u[2], u[3])
        return pad
      end
    end
    pad[8] = true -- D: end the turn
    st.down = true
    return pad
  end
  st.tries[a[7]] = (st.tries[a[7]] or 0) + 1
  if st.tries[a[7]] > 6 or a[5] == 0 then
    st.tries[a[7]] = 99
    pad[6] = true -- B: let go
    st.down = true
    return pad
  end
  local e = a[5] >= 2 and target_for(rows, a, units)
  if e then
    click(st, m, e[2], e[3])
    return pad
  end
  -- walk: the reachable place closest to the nearest enemy, keeping 2 AP when it can
  local goal, gd = nil, math.huge
  for _, u in ipairs(units) do
    local d = math.abs(u[2] - a[2]) + math.abs(u[3] - a[3])
    if alive(u) and not mine(u) and d < gd then goal, gd = u, d end
  end
  local dist = flood(rows, goal[2], goal[3])
  local spot, sd = nil, dist[a[3] * 32 + a[2]] or math.huge
  for _, p in ipairs(reach) do
    local steps = math.abs(p[2] - a[2]) + math.abs(p[3] - a[3])
    local d = dist[p[3] * 32 + p[2]] or math.huge
    if steps > 0 and (steps <= a[5] - 2 or a[5] < 3) and d < sd then spot, sd = p, d end
  end
  if spot then
    click(st, m, spot[2], spot[3])
  else
    st.tries[a[7]] = 99
    pad[6] = true
    st.down = true
  end
  return pad
end

return bot
