-- A bot for Ages of Ember: it presses buttons like a player. Settlers walk to the nearest good free
-- site and found a city, soldiers fortify where they stand (in the city that built them), cities grow,
-- build guards, settlers and buildings, and the capital raises the Ember Spire.
local bot = {}
local W, H = 40, 26
local FOOD = { [0] = 1, 1, 2, 1, 1, 0, 0, 0 }
local PROD = { [0] = 0, 0, 0, 1, 2, 2, 1, 1 }
local WANT_TECH = { "archery", "masonry", "pottery", "writing", "ember_lore", "riding", "iron", "chivalry" }

function bot.new() return { t = 0, tries = 0 } end
function bot.done(st, m) return m:global("state") == "end" end

local function walkable(ter, x, y)
  if x < 0 or y < 0 or x >= W or y >= H then return false end
  local t = ter[y * W + x + 1]
  return t ~= 0 and t ~= 1 and t ~= 6
end

local function site_ok(m, ter, x, y)
  local t = ter[y * W + x + 1]
  if t == 4 or t == 5 then return false end
  for _, c in ipairs(m:global("cities")) do
    if math.max(math.abs(c.x - x), math.abs(c.y - y)) < 3 then return false end
  end
  local s = 0
  for dy = -1, 1 do
    for dx = -1, 1 do
      local v = ter[(y + dy) * W + x + dx + 1]
      if v then s = s + FOOD[v] * 3 + PROD[v] * 2 end
    end
  end
  return s >= 12
end

-- first step (dx, dy) from the settler toward the nearest good site, 0, 0 to found here, nil if none is left
local function settle_step(m, u)
  local ter = m:global("ter")
  local start = u.y * W + u.x
  local prev, q, head = { [start] = start }, { start }, 1
  while head <= #q do
    local i = q[head]
    head = head + 1
    local x, y = i % W, i // W
    if site_ok(m, ter, x, y) then
      if i == start then return 0, 0 end
      while prev[i] ~= start do i = prev[i] end
      return i % W - u.x, i // W - u.y
    end
    for dy = -1, 1 do
      for dx = -1, 1 do
        local k = (y + dy) * W + x + dx
        if (dx ~= 0 or dy ~= 0) and walkable(ter, x + dx, y + dy) and not prev[k] then
          prev[k] = i
          q[#q + 1] = k
        end
      end
    end
  end
end

local function want_build(m, c, items)
  local have = {}
  for _, it in ipairs(items) do have[it] = true end
  local guards, mine, settlers = 0, 0, 0
  for _, u in ipairs(m:global("units")) do
    if u.o == 0 and u.t == 0 then settlers = settlers + 1 end
    if u.o == 0 and u.t > 0 and u.x == c.x and u.y == c.y then guards = guards + 1 end
  end
  for _, o in ipairs(m:global("cities")) do if o.o == 0 then mine = mine + 1 end end
  local guard = have.archer and "archer" or "warrior"
  if guards == 0 then return guard end
  if mine + settlers < 5 and have.settler then return "settler" end
  if guards < 2 then return guard end
  for _, it in ipairs({ "walls", "granary", "library", "workshop", "spire" }) do if have[it] then return it end end
  return guard
end

local function choose(st, m, pad, want)
  local items, menu = m:global("list_items"), m:global("menu")
  local target = 0
  for i, it in ipairs(items) do if it == want then target = i - 1 end end
  if menu < target then pad[4] = true elseif menu > target then pad[3] = true else pad[5] = true end
end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  st.t = st.t + 1
  if st.t % 2 == 0 then return pad end -- let go between presses
  local state = m:global("state")
  if state == "title" then
    if m:global("has_save") and m:global("menu") == 0 then pad[4] = true else pad[5] = true end
  elseif state == "city" then
    choose(st, m, pad, want_build(m, m:global("city_open"), m:global("list_items")))
  elseif state == "tech" then
    local techs = m:global("TECHS")
    local known, items = {}, m:global("list_items")
    for _, t in ipairs(items) do known[techs[t + 1]] = t end
    for _, name in ipairs(WANT_TECH) do
      if known[name] then
        local want = known[name]
        local menu, target = m:global("menu"), 0
        for i, t in ipairs(items) do if t == want then target = i - 1 end end
        if menu < target then pad[4] = true elseif menu > target then pad[3] = true else pad[5] = true end
        break
      end
    end
  elseif state == "play" then
    local sel = m:global("sel")
    if sel < 0 or m:global("look") then
      pad[8] = true -- D: end the turn
      return pad
    end
    local u = m:global("units")[sel + 1]
    if u.t == 0 then
      st.tries = st.tries + 1
      local dx, dy = settle_step(m, u)
      if dx == nil or st.tries > 40 then
        pad[6] = true -- B: no free land left (or stuck): skip
        st.tries = 0
      elseif dx == 0 and dy == 0 then
        pad[5] = true
        st.tries = 0
      else
        pad[1], pad[2], pad[3], pad[4] = dx < 0, dx > 0, dy < 0, dy > 0
      end
    else
      pad[5] = true -- fortify
    end
  end
  return pad
end

return bot
