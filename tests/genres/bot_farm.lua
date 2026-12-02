-- A bot farmer for Thistledown Farm: it tills a row of plots, plants turnips, waters them every
-- day, harvests, ships, buys more seeds and goes to bed, using only the buttons.
local bot = {}
local TILE = 16
local PLOTS = {}
for x = 22, 29 do PLOTS[#PLOTS + 1] = { x, 8 } end

function bot.new() return { toggle = false, days = 0, buying = 0 } end
function bot.done(st, m) return m:global("farm").day >= st.until_day end

-- Walk onto tile (tx, ty), toward its middle; true once we are on it (the game uses the tile you
-- stand on to decide which tile is in front of you, so the exact pixel does not matter).
local function go(pad, me, tx, ty)
  local cx, cy = math.floor(me.x / TILE), math.floor(me.y / TILE)
  local gx, gy = tx * TILE + 8, ty * TILE + 8
  if cx ~= tx or math.abs(me.x - gx) > 5 then
    pad[me.x < gx and 2 or 1] = true
    return false
  end
  if cy ~= ty then
    pad[me.y < gy and 4 or 3] = true
    return false
  end
  return true
end

local function select_tool(pad, st, m, name)
  local tools = m:global("TOOLS")
  local want
  for i, t in ipairs(tools) do if t == name then want = i - 1 end end
  if m:global("tool") ~= want then pad[8] = st.toggle; return false end
  return true
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state == "shop" then
    if st.buying > 0 then
      if st.toggle then pad[5] = true; st.buying = st.buying - 1 end
    else
      pad[6] = true
    end
    return pad
  end
  if state ~= "play" then
    pad[5] = st.toggle
    return pad
  end
  local farm = m:global("farm")
  local me = { x = m:global("px"), y = m:global("py") }
  local inv = farm.inv
  local function act(tool, tx, ty)
    -- stand above (tx, ty), face down and use the tool
    if not go(pad, me, tx, ty - 1) then return true end
    if m:global("face") ~= 0 then pad[4] = true; return true end
    if select_tool(pad, st, m, tool) then pad[5] = st.toggle end
    return true
  end
  if m:global("energy") < 12 then
    if inv.turnip > 0 then pad[6] = st.toggle; return pad end
  else
    if m:global("water") == 0 then
      if not go(pad, me, 31, 12) then return pad end
      if m:global("face") ~= 0 then pad[4] = true; return pad end
      if select_tool(pad, st, m, "can") then pad[5] = st.toggle end
      return pad
    end
    for _, p in ipairs(PLOTS) do
      local k = p[1] .. "," .. p[2]
      local crop = farm.crops[k]
      if not farm.soil[k] then return act("hoe", p[1], p[2]) and pad end
      if not crop and inv.turnip_seeds > 0 then return act("turnip", p[1], p[2]) and pad end
      if crop and crop[1] ~= "dead" and crop[2] >= 4 then return act("hand", p[1], p[2]) and pad end
      if crop and farm.soil[k] == 1 and not farm.rain then return act("can", p[1], p[2]) and pad end
      if crop and crop[1] == "dead" then return act("hand", p[1], p[2]) and pad end
    end
    if inv.turnip > 1 then
      if not go(pad, me, 7, 5) then return pad end
      if m:global("face") ~= 1 then pad[3] = true; return pad end
      if select_tool(pad, st, m, "hand") then pad[5] = st.toggle end
      return pad
    end
    local clock = m:global("clock")
    if inv.turnip_seeds < 8 and farm.gold >= 40 and clock > 3 * 360 and clock < 11 * 360 then
      if not go(pad, me, 33, 5) then return pad end
      if m:global("face") ~= 1 then pad[3] = true; return pad end
      if select_tool(pad, st, m, "hand") then
        pad[5] = st.toggle
        st.buying = math.min(8, farm.gold // 20) * 2
      end
      return pad
    end
  end
  -- nothing left to do: bed (the house door is above tile 4,5)
  if not go(pad, me, 4, 5) then return pad end
  if m:global("face") ~= 1 then pad[3] = true; return pad end
  if select_tool(pad, st, m, "hand") then pad[5] = st.toggle end
  return pad
end

return bot
