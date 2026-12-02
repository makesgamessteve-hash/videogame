-- A bot for Bastion Path: it ranks the build tiles by how much road (and bat flight line) they
-- cover, builds a mix of towers there with the mouse, upgrades them with spare gold, sends the
-- waves at triple speed and plays the four maps in order.
local bot = {}
local TILE, TOP, MW = 16, 20, 20
local COST = { 50, 80, 70, 120 }
local UP = { { 45, 80 }, { 70, 120 }, { 60, 100 }, { 100, 160 } }
local ORDER = { 0, 0, 1, 2, 3, 0, 1, 3, 2, 0, 3, 1, 3, 0, 1, 3 }

function bot.new() return { toggle = false, clicks = nil, losses = 0, map = -1, spots = nil, built = 0 } end
function bot.done(st, m) return m:global("state") == "victory" end

local function center(i) return (i % MW) * TILE + 8, TOP + (i // MW) * TILE + 8 end

-- Every grass tile with how much road and flight line its towers would reach.
local function rank(m)
  local grid, px, py, n = m:global("grid"), m:global("path-x"), m:global("path-y"), m:global("path-n")
  local fx0, fy0, fx1, fy1 = m:global("fly-x0"), m:global("fly-y0"), m:global("fly-x1"), m:global("fly-y1")
  local spots = {}
  for i = 0, 199 do
    if grid[i + 1] == 0 then
      local x, y = center(i)
      local ground, air = 0, 0
      for k = 1, n do
        if (px[k] - x) ^ 2 + (py[k] - y) ^ 2 < 48 * 48 then ground = ground + 1 end
      end
      for k = 0, 20 do
        local ax, ay = fx0 + (fx1 - fx0) * k / 20, fy0 + (fy1 - fy0) * k / 20
        if (ax - x) ^ 2 + (ay - y) ^ 2 < 48 * 48 then air = air + 1 end
      end
      spots[#spots + 1] = { i = i, ground = ground, air = air }
    end
  end
  return spots
end

local function best_spot(st, towers, kind)
  local best, bi = -1, nil
  for _, s in ipairs(st.spots) do
    if not towers[s.i + 1] then
      local v = s.ground + (kind == 1 and 0 or s.air * 0.6)
      if v > best then best, bi = v, s.i end
    end
  end
  return bi
end

local function click(st, x, y)
  st.clicks = st.clicks or {}
  table.insert(st.clicks, { x, y, true })
  table.insert(st.clicks, { x, y, false })
end

-- The next thing to buy: {tile, option} or nil.
local function plan(st, m)
  local gold, wave, towers = m:global("gold"), m:global("wave"), m:global("towers")
  local count = 0
  for i = 1, 200 do if towers[i] then count = count + 1 end end
  local want = 3 + wave + m:global("mapn")
  local kind = ORDER[(count % #ORDER) + 1]
  if count < want then
    if gold >= COST[kind + 1] then return best_spot(st, towers, kind), kind end
    if count < 3 then return nil end
  end
  local pick, low = nil, 9
  for i = 1, 200 do
    local t = towers[i]
    if t and t[2] < 2 and t[2] < low and gold >= UP[t[1] + 1][t[2] + 1] then pick, low = i - 1, t[2] end
  end
  if pick then return pick, 0 end
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  if st.clicks and #st.clicks > 0 then
    local c = table.remove(st.clicks, 1)
    m:mouse(c[1], c[2], c[3])
    return pad
  end
  if st.pending then                      -- the menu is open now: press the option
    local k = st.pending
    st.pending = nil
    if m:global("menu") then click(st, 68 + k * 48 + 22, m:global("menu-y") + 17) end
    return pad
  end
  m:mouse(0, 0, false)
  local state = m:global("state")
  if state == "build" or state == "wave" then
    if st.map ~= m:global("mapn") or not st.spots then
      st.map, st.spots = m:global("mapn"), rank(m)
    end
    if m:global("speed") < 3 then click(st, 240, 10); return pad end
    if m:global("menu") then pad[6] = st.toggle; return pad end
    local tile, option = plan(st, m)
    if tile then
      local x, y = center(tile)
      click(st, x, y)
      st.pending = option
    elseif state == "build" then
      click(st, 290, 10)
    end
    return pad
  end
  if state == "lost" and st.toggle then st.losses = st.losses + 1 end
  pad[5] = st.toggle
  return pad
end

return bot
