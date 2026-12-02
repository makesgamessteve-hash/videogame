-- A bot for Shadow Ledger: it presses buttons like a player and reads the game (app_world) to know
-- the map and the guards. It plans a way to keys, loot, the page and the exit that keeps to the
-- shadows (lamplight costs more), and before each step it looks ahead: if a guard on its round will
-- see the next tiles soon, it waits (or backs off). It knocks out guards it reaches from behind,
-- and if one starts a chase it runs and drops smoke.
local bot = {}
local W, H = 32, 18

-- app_world: { tag, phase, level, map, thief, guards, coins, fx, stats, best, tick, msg, msg timer, sounds, rating, rows }
-- map: { -4, first, last, tiles... }; thief: { tag, x, y, fx, fy, keys, coins, smokes, steps, noise, run }
-- guard: { tag, x, y, facing, mode, suspicion, timer, path, round, waypoint, spot }; tuples: { -1, a, b }
function bot.new()
  return { t = 0, caught = 0, wait = 0, plan = nil, replan = 0, levels = {}, was = -1, stuck = 0, last = nil }
end

function bot.done(st, m)
  local w = m:global("app_world")
  return w ~= nil and w[2] == 5
end

local function tile(map, x, y)
  if x < 0 or y < 0 or x >= W or y >= H then return "#" end
  return map[y * W + x + 4]
end

local function walkable(c, keys) return c ~= "#" and c ~= "c" and c ~= "w" and (c ~= "D" or keys > 0) end
local function opaque(c) return c == "#" or c == "c" or c == "D" end

local function clear(map, x0, y0, x1, y1)
  local d = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
  local n = math.max(1, math.floor(d / 6))
  for i = 1, n - 1 do
    local f = i / n
    if opaque(tile(map, math.floor((x0 + (x1 - x0) * f) / 16), math.floor((y0 + (y1 - y0) * f) / 16))) then return false end
  end
  return true
end

-- could a guard at (gx, gy) facing a see the middle of tile (tx, ty)? (with a safety margin)
local function sees(map, gx, gy, a, tx, ty, wide)
  local px, py = tx * 16 + 8, ty * 16 + 8
  local vx, vy = px - gx, py - gy
  local d = math.sqrt(vx * vx + vy * vy)
  local reach = tile(map, tx, ty) == "," and 40 or 110
  if d > reach then return false end
  if d < 18 then return true end
  if vx * math.cos(a) + vy * math.sin(a) < (wide and 0.3 or 0.62) * d then return false end
  return clear(map, gx, gy, px, py)
end

-- where a guard on its round will be over the next frames: { {x, y, facing}, ... } every 8 frames
local function future(g)
  local x, y, a, timer, wp = g[2], g[3], g[4], g[7], g[10]
  local route = g[9]
  local out = { { x, y, a } }
  if g[5] ~= 0 then return out end
  for f = 1, 40 do
    local r = route[wp + 1]
    local tx, ty = r[2] * 16 + 8, r[3] * 16 + 8
    if timer > 0 then
      timer = timer - 1
      local want = math.atan(ty - y, tx - x)
      local d = math.atan(math.sin(want - a), math.cos(want - a))
      a = a + math.max(-0.05, math.min(0.05, d))
    else
      local dx, dy = tx - x, ty - y
      local d = math.sqrt(dx * dx + dy * dy)
      if d <= 0.6 then
        x, y, timer, wp = tx, ty, 45, (wp + 1) % #route
      else
        x, y = x + dx / d * 0.6, y + dy / d * 0.6
        local want = math.atan(dy, dx)
        local e = math.atan(math.sin(want - a), math.cos(want - a))
        a = a + math.max(-0.2, math.min(0.2, e))
      end
    end
    if f % 8 == 0 then out[#out + 1] = { x, y, a } end
  end
  return out
end

-- is tile (tx, ty) watched now or soon by any guard that is awake?
local function watched(map, guards, futures, tx, ty)
  for i, g in ipairs(guards) do
    if g[5] < 6 then
      for _, p in ipairs(futures[i]) do
        if sees(map, p[1], p[2], p[3], tx, ty, g[5] ~= 0) then return true end
      end
    end
  end
  return false
end

-- cheapest way from (sx, sy) to the nearest tile with want(x, y); lamplight costs 4, shadow 1
local function route(map, keys, sx, sy, want)
  local dist, prev = { [sy * W + sx] = 0 }, {}
  local open = { sy * W + sx }
  while #open > 0 do
    local bi, best = 1, dist[open[1]]
    for i = 2, #open do if dist[open[i]] < best then bi, best = i, dist[open[i]] end end
    local cur = table.remove(open, bi)
    local x, y = cur % W, cur // W
    if want(x, y) then
      local path = {}
      while cur ~= sy * W + sx do table.insert(path, 1, { cur % W, cur // W }); cur = prev[cur] end
      return path
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local c = tile(map, nx, ny)
      if walkable(c, keys) then
        local k = ny * W + nx
        local nd = best + (c == "," and 1 or 4)
        if not dist[k] or nd < dist[k] then
          if not dist[k] then open[#open + 1] = k end
          dist[k], prev[k] = nd, cur
        end
      end
    end
  end
end

local function count(map, ch)
  local n = 0
  for i = 4, W * H + 3 do if map[i] == ch then n = n + 1 end end
  return n
end

local function press(pad, i) pad[i] = true end

-- steer toward the middle of tile (tx, ty): line up across the way first, then go
local function steer(pad, x, y, tx, ty)
  local cx, cy = tx * 16 + 8, ty * 16 + 8
  local dx, dy = cx - x, cy - y
  if math.abs(dx) > math.abs(dy) then
    if math.abs(dy) > 1 then press(pad, dy > 0 and 4 or 3) end
    press(pad, dx > 0 and 2 or 1)
  else
    if math.abs(dx) > 1 then press(pad, dx > 0 and 2 or 1) end
    if math.abs(dy) > 0.5 then press(pad, dy > 0 and 4 or 3) end
  end
end

local function sneak(st, w, pad)
  local map, th, guards, stats = w[4], w[5], w[6] or {}, w[9]
  local x, y, keys = th[2], th[3], th[6]
  local tx, ty = math.floor(x / 16), math.floor(y / 16)

  -- knock out a guard we stand right behind
  for _, g in ipairs(guards) do
    local vx, vy = x - g[2], y - g[3]
    if g[5] ~= 3 and g[5] < 6 and vx * vx + vy * vy < 380 and vx * math.cos(g[4]) + vy * math.sin(g[4]) < -2 then
      if st.t % 2 == 0 then press(pad, 5) end
      return
    end
  end

  -- chased: run along the plan and drop smoke when the chaser is close
  local chaser
  for _, g in ipairs(guards) do if g[5] == 3 then chaser = g end end

  -- what to fetch: keys while doors stay shut, then loot, the page, the way out
  local want
  local doors = count(map, "D")
  if keys < doors and count(map, "k") > 0 then want = function(a, b) return tile(map, a, b) == "k" end
  elseif count(map, "$") > 0 and st.loot_tries < 2400 then want = function(a, b) return tile(map, a, b) == "$" end
  elseif stats[7] == 0 then want = function(a, b) return tile(map, a, b) == "O" end
  else want = function(a, b) return tile(map, a, b) == "E" end end
  st.loot_tries = st.loot_tries + 1

  st.replan = st.replan - 1
  if not st.plan or st.replan <= 0 or #st.plan == 0 or (st.plan[1][1] == tx and st.plan[1][2] == ty) then
    if st.plan and #st.plan > 0 and st.plan[1][1] == tx and st.plan[1][2] == ty then table.remove(st.plan, 1) end
    if not st.plan or #st.plan == 0 or st.replan <= 0 then
      st.plan = route(map, keys, tx, ty, want) or {}
      st.replan = 30
    end
  end
  local nxt = st.plan[1]
  if not nxt then return end

  if chaser then
    press(pad, 6) -- run
    local d2 = (chaser[2] - x) ^ 2 + (chaser[3] - y) ^ 2
    if d2 < 3600 then
      if th[8] > 0 and st.t % 2 == 0 then press(pad, 8) end -- smoke
      -- close: get away from it rather than past it
      local bx, by, bd = nxt[1], nxt[2], -1
      for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local nx, ny = tx + d[1], ty + d[2]
        local dd = (nx * 16 + 8 - chaser[2]) ^ 2 + (ny * 16 + 8 - chaser[3]) ^ 2
        if walkable(tile(map, nx, ny), 0) and dd > bd then bx, by, bd = nx, ny, dd end
      end
      steer(pad, x, y, bx, by)
      st.replan = 0
      return
    end
    steer(pad, x, y, nxt[1], nxt[2])
    return
  end

  local futures = {}
  for i, g in ipairs(guards) do futures[i] = future(g) end
  local ahead = false
  for i = 1, math.min(3, #st.plan) do
    if watched(map, guards, futures, st.plan[i][1], st.plan[i][2]) then ahead = true end
  end
  if ahead and st.wait < 600 then
    st.wait = st.wait + 1
    if watched(map, guards, futures, tx, ty) then
      -- back off to a neighbour nobody will see, if there is one
      for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local nx, ny = tx + d[1], ty + d[2]
        if walkable(tile(map, nx, ny), 0) and not watched(map, guards, futures, nx, ny) then
          steer(pad, x, y, nx, ny)
          st.replan = 0
          return
        end
      end
    end
    -- stand still in the middle of the tile
    return
  end
  st.wait = 0
  steer(pad, x, y, nxt[1], nxt[2])
end

function bot.buttons(st, m)
  st.t = st.t + 1
  local pad = { false, false, false, false, false, false, false, false, false }
  local w = m:global("app_world")
  if not w then return pad end
  local phase = w[2]
  if phase ~= st.was then
    if phase == 3 then st.caught = st.caught + 1 end
    if phase == 4 then st.levels[w[3] + 1] = { rating = w[15], frames = w[9][2], seen = w[9][3], loot = w[9][4], takedowns = w[9][6] } end
    if phase == 2 then st.plan, st.wait, st.loot_tries = nil, 0, 0 end
    st.was = phase
  end
  if phase == 2 then
    sneak(st, w, pad)
  elseif phase == 6 then
    if st.t % 2 == 0 then press(pad, 9) end
  elseif phase ~= 5 and st.t % 2 == 0 then
    press(pad, 5)
  end
  return pad
end

return bot
