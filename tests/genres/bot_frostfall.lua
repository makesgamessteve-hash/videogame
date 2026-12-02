-- A bot for Frostfall: it plays with the buttons like a person. It searches the wreck, chops and mines,
-- crafts an axe, a spear, a pickaxe, a campfire and a shelter, and makes camp by the crash. By day it
-- fishes and gathers wood; at night it feeds the fire, cooks, melts snow and rests. Once the camp
-- stands it builds the signal fire on the ridge and lights it with a torch, then waits for the rescue.
local bot = {}
local W, T = 64, 16
local SNOW, TREE, ROCK, HOLE, CRATE, SHELTER, SIGNAL = 0, 1, 3, 5, 13, 20, 23
local SOLID = { [1] = true, [3] = true, [5] = true, [6] = true, [7] = true, [8] = true, [11] = true, [12] = true,
  [13] = true, [14] = true, [15] = true, [16] = true, [17] = true, [18] = true, [19] = true, [22] = true, [23] = true }
local ITEMS = { "wood", "stone", "berry", "meat", "cooked", "fish", "cfish", "fur", "water", "scrap", "cloth", "tin",
  "mush", "axe", "pick", "spear", "torch", "coat", "fire", "shelter", "cabin", "chest", "signal" }
local RECIPE = { axe = 0, pick = 1, spear = 2, torch = 3, fire = 4, shelter = 5, signal = 9 }
local COST = { axe = { { "wood", 3 }, { "stone", 2 } }, pick = { { "wood", 3 }, { "stone", 3 }, { "scrap", 1 } },
  spear = { { "wood", 3 }, { "stone", 1 } }, torch = { { "wood", 2 }, { "cloth", 1 } }, fire = { { "wood", 4 }, { "stone", 4 } },
  shelter = { { "wood", 10 } }, signal = { { "wood", 16 }, { "stone", 6 }, { "cloth", 2 } } }
local FIRE_MENU = { "f_wood", "f_meat", "f_fish", "f_snow", "f_rest" }
local EDIBLE = { "cfish", "cooked", "tin", "mush", "berry" }
local DIR = { { 0, 1, 4 }, { 0, -1, 3 }, { -1, 0, 1 }, { 1, 0, 2 } } -- down, up, left, right: dx, dy, arrow button
local FUEL_TOP = 560

function bot.new() return { t = 0, prev = {}, path = nil, still = 0, lx = 0, ly = 0, menu = nil, fights = 0 } end
function bot.done(st, m) return m:global("state") == "end" end

-- breadth-first search over walkable tiles from `from`. `stand` is a tile to reach, or `want(j, kind)` picks a
-- target next to which to stand. Returns the path (tiles after `from`), the way to face and the target tile.
local function search(tile, from, stand, want)
  local prev, q, head = { [from] = -1 }, { from }, 1
  local function back(i)
    local path = {}
    while i ~= from do table.insert(path, 1, i); i = prev[i] end
    return path
  end
  while head <= #q do
    local i = q[head]
    head = head + 1
    if i == stand then return back(i) end
    local x, y = i % W, i // W
    for d, v in ipairs(DIR) do
      local nx, ny = x + v[1], y + v[2]
      if nx >= 0 and nx < W and ny >= 0 and ny < W then
        local j = ny * W + nx
        if want and want(j, tile[j + 1]) then return back(i), d, j end
        if prev[j] == nil and not SOLID[tile[j + 1]] then
          prev[j] = i
          q[#q + 1] = j
        end
      end
    end
  end
end

local function bag_list(inv)
  local out = {}
  for _, k in ipairs(ITEMS) do if inv[k] > 0 then out[#out + 1] = k end end
  out[#out + 1] = "snow"
  return out
end

local function index_of(list, want)
  for i, k in ipairs(list) do if k == want then return i - 1 end end
end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  st.t = st.t + 1
  local function tap(k) if not st.prev[k] then pad[k] = true end end
  local function done() st.prev = pad; return pad end
  local state = m:global("state")
  if state == "title" then tap(5) return done() end
  local inv, sel = m:global("inv"), m:global("menu_sel")
  -- in a menu: move to the wanted line, then press A once (one key at a time, released in between)
  local function pick(at)
    if st.prev[3] or st.prev[4] or st.prev[5] then return false end
    if sel < at then tap(4) elseif sel > at then tap(3) else tap(5) return true end
    return false
  end
  local fuel = 0
  for _, f in ipairs(m:global("fires") or {}) do if f[1] == st.camp then fuel = f[2] end end

  if state == "map" then tap(9) return done() end
  if state == "craft" then
    if not st.menu or st.menu.done then tap(6); st.menu = nil return done() end
    if pick(st.menu.craft) then st.menu.done = true end
    return done()
  end
  if state == "bag" then
    local at = st.menu and not st.menu.done and index_of(bag_list(inv), st.menu.use)
    if not at then tap(7); st.menu = nil return done() end
    if pick(at) then st.menu.done = true end
    return done()
  end
  if state == "fire" then
    local want
    if fuel < FUEL_TOP and inv.wood > 0 then want = "f_wood"
    elseif inv.fish > 0 then want = "f_fish"
    elseif inv.meat > 0 then want = "f_meat"
    elseif inv.water < 4 then want = "f_snow"
    elseif st.menu and st.menu.rest and fuel > 60 then want = "f_rest" end
    if not want then tap(6); st.menu = nil return done() end
    pick(index_of(FIRE_MENU, want))
    return done()
  end
  if state ~= "play" then return done() end

  local tile = m:global("tile")
  local px, py, face = m:global("px"), m:global("py"), m:global("face")
  local ptx, pty = math.floor(px / T), math.floor(py / T)
  local here = pty * W + ptx
  local centred = math.abs(px - (ptx * T + 8)) < 4.5 and math.abs(py - (pty * T + 8)) < 4.5
  local near = math.abs(px - (ptx * T + 8)) < 7 and math.abs(py - (pty * T + 8)) < 7 -- facing may nudge you a step
  local food, water = m:global("food"), m:global("water")
  local h, day = m:global("mins") / 60, m:global("day")
  local fishes = inv.fish + inv.cfish + inv.cooked
  local low = inv.wood < 10 or fishes < 2
  if low then st.stock = true end -- once low, stock up properly before going home
  if inv.wood >= 25 and fishes >= 4 then st.stock = false end
  if st.spot and tile[st.spot + 1] == SHELTER then st.camp = st.spot - W end

  if m:global("resting") then
    if h >= 7 and h < 14 and low then tap(6) end -- get up and gather while it is light
    return done()
  end
  local function use(item) st.menu = { use = item }; tap(7) end
  local function has(item)
    for _, c in ipairs(COST[item]) do if inv[c[1]] < c[2] then return false, c[1] end end
    return true
  end

  -- a wolf close by: turn on it and fight with the spear
  for _, a in ipairs(m:global("animals") or {}) do
    local dx, dy = a.x - px, a.y - py
    if a.kind == 2 and dx * dx + dy * dy < 36 * 36 then
      if dx * dx + dy * dy < 20 * 20 then pad[5] = true
      else
        if dx > 2 then pad[2] = true elseif dx < -2 then pad[1] = true end
        if dy > 2 then pad[4] = true elseif dy < -2 then pad[3] = true end
      end
      st.path = nil
      if not st.fighting then st.fights = st.fights + 1 end
      st.fighting = true
      return done()
    end
  end

  st.fighting = false

  -- eat and drink, and light a torch in the dark
  if food < 45 then
    for _, k in ipairs(EDIBLE) do if inv[k] > 0 then use(k) return done() end end
    if food < 10 and inv.fish > 0 then use("fish") return done() end
  end
  if water < 45 and inv.water > 0 then use("water") return done() end
  if water < 20 and inv.water == 0 then use("snow") return done() end
  local dark = h >= 19.5 or h < 5.5
  if inv.torch > 1 and dark ~= m:global("torch_lit") and not (st.camp and here == st.camp + W) then tap(8) return done() end
  if m:global("fish_t") > 0 then st.job = "bite" return done() end -- wait for a bite

  -- choose the job: a place to stand (and maybe a tile to face and use there)
  local stand, want, face_to, act
  local crates = false
  for i = 1, #tile do if tile[i] == CRATE then crates = true break end end
  local need
  for _, k in ipairs({ "axe", "spear", "fire", "shelter", "pick" }) do
    if inv[k] == 0 and not ((k == "fire" and st.spot) or (k == "shelter" and st.camp)) then need = k break end
  end
  if not need and inv.torch == 0 then need = "torch" end
  local signal_tile
  for x = 0, W - 1 do for y = 1, 7 do if tile[y * W + x + 1] == SIGNAL then signal_tile = y * W + x end end end
  if not need and st.camp and not signal_tile and inv.signal == 0 and day >= 2 and h >= 7 and h < 15 then need = "signal" end
  local evening = h >= 18.5 or h < 6.5

  if crates then
    want = function(j, k) return k == CRATE end
    st.job = "crates"
  elseif need and has(need) then
    st.menu = { craft = RECIPE[need] }
    tap(6)
    return done()
  elseif (inv.fire > 0 or st.spot) and inv.shelter > 0 and not st.camp then
    -- make camp on the lake shore: the fire, and the shelter just under it
    if not st.spot then
      local gnd = m:global("gnd")
      local lake = m:global("lake")
      local cx, cy = lake[1], lake[2] - lake[4] - 3
      for r = 0, 12 do
        for y = cy - r, cy + r do
          for x = cx - r, cx + r do
            local ok = not st.spot
            for dy = -1, 2 do
              local j = (y + dy) * W + x + 1
              if tile[j] ~= SNOW or gnd[j] ~= 0 then ok = false end
            end
            if ok then st.spot = y * W + x end
          end
        end
      end
    end
    local item = tile[st.spot - W + 1] == SNOW and "fire" or "shelter"
    stand = item == "fire" and st.spot or st.spot + W
    if here == stand and near and (face == 1 or centred) then
      if face ~= 1 then pad[3] = true else use(item) end
      return done()
    end
  elseif need then
    local _, lack = has(need)
    local kind = lack == "stone" and ROCK or TREE
    want = function(j, k) return k == kind end
    st.job = "gather"
  elseif inv.signal > 0 then
    local target = 3 * W + m:global("ridge_x") + 5
    stand = target + W
    if here == stand and near and (face == 1 or centred) then
      if face ~= 1 then pad[3] = true else use("signal") end
      return done()
    end
  elseif signal_tile and not m:global("signal_lit") then
    want = function(j, k) return k == SIGNAL end
  elseif st.camp and (evening or not st.stock) and (inv.wood > 0 or fuel > 60) then
    -- home: feed the fire, cook, melt snow and rest
    stand = st.camp + W
    st.job = "home"
    if here == stand then
      if face ~= 1 then pad[3] = true else st.menu = { rest = true }; tap(5) end
      return done()
    end
  elseif inv.wood < 25 and (inv.wood < 10 or fishes >= 4) then
    want = function(j, k) return k == TREE end
    st.job = "wood"
  else
    want = function(j, k) return k == HOLE end
    st.job = "fish"
  end

  -- walk there: find a path, follow it, then face the target and use it
  if st.goal_stand ~= stand or st.goal_want ~= (want ~= nil) then st.path = nil end
  st.goal_stand, st.goal_want = stand, want ~= nil
  if st.target and want and not want(st.target, tile[st.target + 1]) then st.path = nil end
  if not st.path or st.t % 300 == 0 then
    st.path, st.dir, st.target = search(tile, here, stand, want)
    st.path = st.path or {}
  end
  local nxt = st.path[1] or (not centred and here) -- at the end, step into the middle of the tile
  if nxt then
    local tx, ty = nxt % W * T + 8, nxt // W * T + 8
    if math.abs(px - tx) <= 1.5 and math.abs(py - ty) <= 1.5 then
      table.remove(st.path, 1)
    else
      if px < tx - 1 then pad[2] = true elseif px > tx + 1 then pad[1] = true end
      if py < ty - 1 then pad[4] = true elseif py > ty + 1 then pad[3] = true end
    end
    if math.abs(px - st.lx) + math.abs(py - st.ly) < 0.1 then st.still = st.still + 1 else st.still = 0 end
    st.lx, st.ly = px, py
    if st.still > 60 then st.path, st.still = nil, 0 end
    return done()
  end
  if want and st.target then
    if face ~= st.dir - 1 then pad[DIR[st.dir][3]] = true return done() end
    local k = tile[st.target + 1]
    if k == HOLE or k == SIGNAL then tap(5) else pad[5] = true end
  end
  return done()
end

return bot
