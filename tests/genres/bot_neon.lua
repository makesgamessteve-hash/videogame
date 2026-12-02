-- A bot that plays Neon Siege through its buttons, like a person would: it reads the game's
-- state, walks a shortest path to the next key card or the exit, and shoots what it can see.
local bot = {}

local WALL = { ["#"] = true, B = true, M = true, N = true, S = true, P = true, C = true, X = true }

local function wrap(a)
  while a > math.pi do a = a - 2 * math.pi end
  while a < -math.pi do a = a + 2 * math.pi end
  return a
end

local function passable(map, x, y, me)
  local row = map[y + 1]
  local c = row and row:sub(x + 1, x + 1) or "#"
  if c == "" or WALL[c] then return false end
  if c == "R" then return me.red end
  if c == "U" then return me.blue end
  return true
end

-- Next cell on a shortest path from (sx, sy) to any cell for which goal(x, y) is true.
local function path_step(map, me, sx, sy, goal)
  local prev, queue, head = { [sy * 64 + sx] = -1 }, { { sx, sy } }, 1
  while head <= #queue do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    if goal(x, y) then
      local k = y * 64 + x
      while prev[k] ~= sy * 64 + sx and prev[k] ~= -1 do k = prev[k] end
      return k % 64, k // 64, #queue
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      if not prev[ny * 64 + nx] and passable(map, nx, ny, me) then
        prev[ny * 64 + nx] = y * 64 + x
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
end

-- Is the straight line from a to b free of walls (sampled every 0.2 cells)?
local function clear_line(map, ax, ay, bx, by)
  local d = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  for i = 1, math.floor(d / 0.2) do
    local t = i * 0.2 / d
    local x, y = math.floor(ax + (bx - ax) * t), math.floor(ay + (by - ay) * t)
    local c = map[y + 1]:sub(x + 1, x + 1)
    if WALL[c] or c == "D" or c == "R" or c == "U" then return false end
  end
  return true
end

function bot.new() return { frame = 0, deaths = 0, toggle = false } end

function bot.done(st, m) return m:global("state") == 5 end

-- Buttons for one frame: {left, right, up, down, a, b, c, d, start}.
function bot.buttons(st, m)
  st.frame = st.frame + 1
  st.toggle = not st.toggle
  local state = m:global("state")
  local pad = { false, false, false, false, false, false, false, false, false }
  if state ~= 2 then
    if state == 3 and st.toggle then st.deaths = st.deaths + (st.was_dead and 0 or 1) end
    st.was_dead = state == 3
    pad[5] = st.toggle
    return pad
  end
  st.was_dead = false
  local me, level = m:global("me"), m:global("level")
  local map = m:global("maps")[level + 1]
  local mx, my = math.floor(me.x), math.floor(me.y)
  -- fight: the nearest awake enemy in plain sight
  local target, best = nil, 9
  for _, e in ipairs(m:global("mobs")) do
    if e.alive and e.kind < 3 then
      local d = math.sqrt((e.x - me.x) ^ 2 + (e.y - me.y) ^ 2)
      if d < best and clear_line(map, me.x, me.y, e.x, e.y) then target, best = e, d end
    end
  end
  -- the best weapon with ammo: plasma rifle, then shotgun
  local want = (me.has[3] and me.ammo[3] > 0) and 2 or (me.has[2] and me.ammo[2] > 0) and 1 or 0
  if me.weapon ~= want then pad[8] = st.toggle end
  -- hurt: fetch a medkit first, unless an enemy is right there
  local medkit
  if me.hp < 45 and (not target or best > 3) then
    for _, it in ipairs(m:global("items")) do
      if it.alive and it.kind == 0 then medkit = it end
    end
    if medkit then target = nil end
  end
  local aim
  if target then
    aim = math.atan(target.y - me.y, target.x - me.x)
  else
    -- walk: key cards first, then the exit
    local keys = {}
    for _, it in ipairs(m:global("items")) do
      if it.alive and (it.kind == 4 or it.kind == 5) then keys[#keys + 1] = it end
    end
    if medkit then keys = { medkit } end
    local function goal(x, y)
      for _, k in ipairs(keys) do
        if math.floor(k.x) == x and math.floor(k.y) == y then return true end
      end
      if #keys > 0 then return false end
      for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        if map[y + d[2] + 1]:sub(x + d[1] + 1, x + d[1] + 1) == "X" then st.exit_dir = d; return true end
      end
      return false
    end
    -- like a thorough player: first everything worth picking up, then key cards and the exit
    local items = {}
    for _, it in ipairs(m:global("items")) do
      if it.alive and (it.kind ~= 0 or me.hp < 100) then items[math.floor(it.y) * 64 + math.floor(it.x)] = true end
    end
    local nx, ny = path_step(map, me, mx, my, function(x, y) return items[y * 64 + x] end)
    if not nx then nx, ny = path_step(map, me, mx, my, goal) end
    if nx and (nx ~= mx or ny ~= my) then
      aim = math.atan(ny + 0.5 - me.y, nx + 0.5 - me.x)
    elseif st.exit_dir then
      aim = math.atan(st.exit_dir[2], st.exit_dir[1])
    end
  end
  if aim then
    local diff = wrap(aim - me.a)
    if diff < -0.06 then pad[1] = true elseif diff > 0.06 then pad[2] = true end
    if target then
      pad[5] = math.abs(diff) < 0.12
      pad[4] = best < 1.5
      if target.kind == 2 and math.abs(diff) < 0.12 then -- dodge the Warden's fans: step sideways
        pad[7] = true
        local left = (st.frame // 70) % 2 == 0
        pad[1], pad[2] = left, not left
      end
    elseif math.abs(diff) < 0.5 then
      pad[3] = true
    end
  end
  return pad
end

return bot
