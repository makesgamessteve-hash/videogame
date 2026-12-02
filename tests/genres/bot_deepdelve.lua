-- A bot for Deepdelve: it presses buttons like a player. It reads the game (app_world) to know the map,
-- walks the shortest way (BFS) to monsters it can see, then to every item, then to the stairs; it wields
-- and wears the best gear, eats when hungry and drinks potions when hurt. On floor 5 it fights the
-- Guardian and takes the Ember Heart.
local bot = {}
local W, H = 40, 24

-- app_world: { tag, phase, depth, level, hero, monsters, items, seed, messages, menu, timer, fx, lore, best, turns, sounds }
-- level: { tag, map, seen, visible } with arrays as { -4, first, last, elements... }
-- hero: { tag, x, y, hp, most hp, might, weapon, armour, food, gold, pack, confused, kills, score }
function bot.new() return { t = 0, deaths = 0, was = -1, floor_turns = 0, depth = 0 } end
function bot.done(st, m) local w = m:global("app_world"); return w ~= nil and w[2] == 4 end

local function tile(map, x, y)
  if x < 0 or y < 0 or x >= W or y >= H then return "#" end
  return map[y * W + x + 4]
end

-- BFS from the hero (a monster in the way gets fought). Returns the first step toward the nearest cell where want(x, y)
local function route(map, hx, hy, want)
  local start = hy * W + hx
  local prev, q, head = { [start] = start }, { start }, 1
  while head <= #q do
    local i = q[head]
    head = head + 1
    local x, y = i % W, i // W
    if i ~= start and want(x, y) then
      while prev[i] ~= start do i = prev[i] end
      return i % W - hx, i // W - hy
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local k = ny * W + nx
      if tile(map, nx, ny) ~= "#" and not prev[k] then
        prev[k] = i
        q[#q + 1] = k
      end
    end
  end
end

local function bonus(kind)
  if kind >= 8 and kind <= 10 then return ({ 1, 3, 5 })[kind - 7] end
  if kind >= 11 and kind <= 13 then return ({ 1, 2, 4 })[kind - 10] end
  return 0
end

local function best_gear(hero, lo, hi, slot)
  local b = hero[slot] >= 0 and bonus(hero[slot]) or 0
  for _, k in ipairs(hero[11] or {}) do if k >= lo and k <= hi then b = math.max(b, bonus(k)) end end
  return b
end

-- is this item on the floor worth the walk?
local function useful(hero, kind, lore)
  if kind <= 4 and lore[kind + 6] == 1 and kind >= 3 then return false end -- known bad potions
  local pack = hero[11] or {}
  if kind >= 15 then return true end
  if kind == 14 then
    local n = 0
    for _, k in ipairs(pack) do if k == 14 then n = n + 1 end end
    return n < 2
  end
  if kind >= 8 and kind <= 10 then return bonus(kind) > best_gear(hero, 8, 10, 7) end
  if kind >= 11 and kind <= 13 then return bonus(kind) > best_gear(hero, 11, 13, 8) end
  return #pack < 11
end

-- what to do in the pack now: index (1-based) and "use" or "drop"
local function pick_item(hero, lore, danger, here_free)
  local pack = hero[11] or {}
  local hp, mhp, food = hero[4], hero[5], hero[9]
  for i, k in ipairs(pack) do
    if k >= 8 and k <= 10 and bonus(k) > (hero[7] >= 0 and bonus(hero[7]) or 0) then return i, "use" end
    if k >= 11 and k <= 13 and bonus(k) > (hero[8] >= 0 and bonus(hero[8]) or 0) then return i, "use" end
    if k == 14 and food < 200 then return i, "use" end
    if k == 6 then return i, "use" end -- the map: read it at once
  end
  for i, k in ipairs(pack) do
    if k <= 2 and lore[k + 6] == 1 and (k ~= 0 or hp * 2 < mhp) then return i, "use" end
    if k == 7 and danger >= 2 then return i, "use" end
  end
  if hp * 4 < mhp then
    for i, k in ipairs(pack) do if k <= 4 and lore[k + 6] == 0 then return i, "use" end end
    for i, k in ipairs(pack) do if k == 5 then return i, "use" end end
  end
  if danger == 0 and hp * 10 >= mhp * 7 then -- safe: find out what the unknown potions do
    for i, k in ipairs(pack) do if k <= 4 and lore[k + 6] == 0 then return i, "use" end end
  end
  if here_free then
    for i, k in ipairs(pack) do
      if (k >= 8 and k <= 13) or (k <= 4 and lore[k + 6] == 1 and k >= 3) then return i, "drop" end -- spare gear, known bad potions
    end
  end
end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  st.t = st.t + 1
  if st.t % 2 == 0 then return pad end -- let go between presses
  local w = m:global("app_world")
  if not w then return pad end
  local ph = w[2]
  if ph == 3 and st.was ~= 3 then st.deaths = st.deaths + 1 end
  st.was = ph
  if ph == 0 or ph == 3 or ph == 5 then pad[5] = true; return pad end
  if ph ~= 1 and ph ~= 2 then return pad end
  local hero, lore = w[5], w[13] or {}
  local map, mons, items = w[4][2], w[6] or {}, w[7] or {}
  local vis = w[4][4]
  local hx, hy = hero[2], hero[3]
  local danger, here_free = 0, true
  for _, mo in ipairs(mons) do
    if vis[mo[4] * W + mo[3] + 4] and math.abs(mo[3] - hx) + math.abs(mo[4] - hy) <= 6 then
      danger = danger + (mo[2] == 7 and 2 or 1)
    end
  end
  for _, it in ipairs(items) do if it[3] == hx and it[4] == hy then here_free = false end end
  local want, how = pick_item(hero, lore, danger, here_free)
  if ph == 2 then
    if not want then pad[6] = true; return pad end
    local menu = w[10]
    if menu < want - 1 then pad[4] = true elseif menu > want - 1 then pad[3] = true
    elseif how == "use" then pad[5] = true else pad[7] = true end
    return pad
  end
  if want then pad[6] = true; return pad end -- B: open the pack
  if danger == 0 and hero[4] * 10 < hero[5] * 7 and hero[9] > 150 then pad[7] = true; return pad end -- C: rest
  if w[3] ~= st.depth then st.depth, st.floor_turns = w[3], 0 end
  st.floor_turns = st.floor_turns + 1
  local dx, dy
  -- 1. fight what you see (close by)
  local seen = {}
  for _, mo in ipairs(mons) do
    if vis[mo[4] * W + mo[3] + 4] and mo[6] ~= 2 and math.abs(mo[3] - hx) + math.abs(mo[4] - hy) <= 8 then
      seen[mo[4] * W + mo[3]] = true -- (not the ones running away)
    end
  end
  if next(seen) then dx, dy = route(map, hx, hy, function(x, y) return seen[y * W + x] end) end
  -- 2. take every item on the floor
  if not dx then
    local at = {}
    for _, it in ipairs(items) do if useful(hero, it[2], lore) then at[it[4] * W + it[3]] = true end end
    if next(at) and st.floor_turns < 600 then dx, dy = route(map, hx, hy, function(x, y) return at[y * W + x] end) end
  end
  -- 3. the Guardian, then the stairs
  if not dx then
    for _, mo in ipairs(mons) do
      if mo[2] == 7 then dx, dy = route(map, hx, hy, function(x, y) return x == mo[3] and y == mo[4] end) end
    end
  end
  if not dx then
    if tile(map, hx, hy) == ">" then pad[5] = true; return pad end
    dx, dy = route(map, hx, hy, function(x, y) return tile(map, x, y) == ">" end)
  end
  if not dx then pad[7] = true; return pad end -- C: wait
  pad[1], pad[2], pad[3], pad[4] = dx < 0, dx > 0, dy < 0, dy > 0
  return pad
end

return bot
