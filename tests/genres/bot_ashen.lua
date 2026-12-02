-- A bot for Ashen Depths: it walks (by breadth-first search over the map) to the nearest monster
-- and fights it, drinks potions when hurt, buys potions at the camp and takes the stairs down.
local bot = {}
local T = 16
local WALK = { [1] = true, [2] = true, [4] = true }

function bot.new() return { toggle = false, deaths = 0, was_dead = false } end
function bot.done(st, m) return m:global("state") == 5 end

-- First step (cell) on a shortest path from (sx, sy) to a cell where goal(x, y) holds.
local function step_to(grid, sx, sy, goal)
  local prev, queue, head = { [sy * 64 + sx] = -1 }, { sy * 64 + sx }, 1
  while head <= #queue do
    local k = queue[head]
    head = head + 1
    local x, y = k % 64, k // 64
    if goal(x, y) and k ~= sy * 64 + sx then
      while prev[k] ~= sy * 64 + sx do k = prev[k] end
      return k % 64, k // 64
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local row = grid[ny + 1]
      local nk = ny * 64 + nx
      if row and WALK[row[nx + 1]] and not prev[nk] then
        prev[nk] = k
        queue[#queue + 1] = nk
      end
    end
  end
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state == 4 and not st.was_dead then st.deaths = st.deaths + 1 end
  st.was_dead = state == 4
  if state == 3 then -- camp: buy red potions with spare gold, then go down
    local me = m:global("me")
    if me.gold >= 25 and me.red < 6 then pad[5] = st.toggle else pad[6] = st.toggle end
    return pad
  end
  if state ~= 1 then
    pad[5] = st.toggle
    return pad
  end
  local me, grid = m:global("me"), m:global("grid")
  if me.hp < me.max_hp * 0.4 and me.red > 0 then pad[7] = st.toggle end
  local mx, my = math.floor(me.x / T), math.floor(me.y / T)
  local target, best = nil, math.huge
  for _, e in ipairs(m:global("mobs")) do
    if e.alive then
      local d = math.abs(e.x - me.x) + math.abs(e.y - me.y)
      if d < best then target, best = e, d end
    end
  end
  local gx, gy
  if target and best < 18 * T then
    local dx, dy = target.x - me.x, target.y - me.y
    local reach = target.kind == 4 and 24 or 14
    local tcx, tcy = math.floor(target.x / T), math.floor(target.y / T)
    local next_to = math.abs(tcx - mx) + math.abs(tcy - my) <= 1 or target.kind == 4
    if math.abs(dx) + math.abs(dy) < reach + 6 and next_to then
      -- face it and strike
      if math.abs(dx) > math.abs(dy) then pad[dx > 0 and 2 or 1] = st.toggle and math.abs(dx) > 10
        if m:global("me").face ~= (dx > 0 and 2 or 3) then pad[dx > 0 and 2 or 1] = true end
      else
        if m:global("me").face ~= (dy > 0 and 0 or 1) then pad[dy > 0 and 4 or 3] = true end
      end
      pad[5] = true
      if target.kind == 4 and me.mana >= 10 then pad[6] = st.toggle end
      return pad
    end
    local tx, ty = math.floor(target.x / T), math.floor(target.y / T)
    gx, gy = step_to(grid, mx, my, function(x, y) return x == tx and y == ty end)
  end
  if not gx then
    gx, gy = step_to(grid, mx, my, function(x, y) return grid[y + 1][x + 1] == 2 end)
  end
  if gx then
    local cx, cy = gx * T + 8, gy * T + 8
    if math.abs(cx - me.x) > 2 then pad[cx > me.x and 2 or 1] = true end
    if math.abs(cy - me.y) > 2 then pad[cy > me.y and 4 or 3] = true end
  end
  return pad
end

return bot
