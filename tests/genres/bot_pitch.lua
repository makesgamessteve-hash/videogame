-- A bot for Pitch Rush: it runs at the ball, slides in on whoever has it, dribbles towards the goal
-- away from the nearest defender, passes when it is crowded and shoots hard into the far corner.
local bot = {}
local CY = 92

function bot.new() return { t = 0, aim = 0, goals = 0, against = 0, matches = 0, pens = 0, last_state = -1 } end
function bot.done(_, m) local s = m:global("state") return s == 5 or s == 6 end

local function tap(st, pad, i) if st.t % 2 == 0 then pad[i] = true end end

local function steer(pad, dx, dy)
  if dx < -2 then pad[1] = true elseif dx > 2 then pad[2] = true end
  if dy < -2 then pad[3] = true elseif dy > 2 then pad[4] = true end
end

-- how far the nearest defender stands from the line the ball would take
local function clearance(P, x0, y0, x1, y1)
  local best = 999
  for i = 7, 10 do
    local o = P[i]
    local dx, dy = x1 - x0, y1 - y0
    local t = math.max(0, math.min(1, ((o.x - x0) * dx + (o.y - y0) * dy) / (dx * dx + dy * dy)))
    local d = math.sqrt((x0 + dx * t - o.x) ^ 2 + (y0 + dy * t - o.y) ^ 2)
    if d < best then best = d end
  end
  return best
end

local function match(m, st, pad)
  local phase = m:global("phase")
  if phase ~= 1 then
    if phase >= 2 then tap(st, pad, 5) end
    return
  end
  local P, ctrl, owner = m:global("P"), m:global("ctrl"), m:global("owner")
  st.stats = st.stats or { poss = 0, shots = 0, passes = 0, lost = 0 }
  local mine = owner >= 1 and owner <= 4
  if mine and not st.had then st.stats.poss = st.stats.poss + 1 end
  if st.had and owner >= 5 then st.stats.lost = st.stats.lost + 1 end
  st.had = mine
  local me = P[ctrl + 1]
  local bx, by = m:global("bx"), m:global("by")
  local d = m:global("dir")[1]
  local gx = d > 0 and 624 or 16
  if owner == ctrl then
    local togoal = math.abs(gx - me.x)
    -- the defender closest in front
    local near = 999
    for i = 6, 10 do
      local o = P[i]
      local ahead = (o.x - me.x) * d
      local dd = math.sqrt((o.x - me.x) ^ 2 + (o.y - me.y) ^ 2)
      if ahead > -4 and dd < near then near = dd end
    end
    local charge = m:global("charge")
    local keeper = P[6]
    local aim = keeper.y < CY and 1 or -1
    local open = clearance(P, me.x, me.y, gx, CY + aim * 17)
    local other = clearance(P, me.x, me.y, gx, CY - aim * 17)
    if other > open + 8 then aim, open = -aim, other end
    if st.shooting or (togoal < 150 and math.abs(me.y - CY) < 50 and (open > 9 or togoal < 70)) then
      if not st.shooting then st.aim = aim end
      st.shooting = true
      steer(pad, d * 10, st.aim * 10)
      if charge < 38 then pad[6] = true else st.shooting = false st.stats.shots = st.stats.shots + 1 end
      return
    end
    if near < 16 and st.t % 2 == 0 then
      steer(pad, d * 10, 0)
      pad[5] = true
      st.stats.passes = st.stats.passes + 1
      return
    end
    local ty = CY
    for i = 7, 10 do
      local o = P[i]
      if math.abs(o.x - me.x) < 40 and (o.x - me.x) * d > 0 and math.abs(o.y - me.y) < 24 then
        ty = o.y > me.y and me.y - 40 or me.y + 40
      end
    end
    steer(pad, (gx - me.x), ty - me.y)
    if m:global("stamina") > 40 and near > 30 then pad[7] = true end
    return
  end
  st.shooting = false
  local bvx, bvy = m:global("bvx"), m:global("bvy")
  local tx, ty = bx + bvx * 6, by + bvy * 6
  -- close down from the goal side
  if owner >= 5 then
    local own = d > 0 and 16 or 624
    tx = tx + (own - tx) * 0.08
  end
  steer(pad, tx - me.x, ty - me.y)
  local dd = math.sqrt((bx - me.x) ^ 2 + (by - me.y) ^ 2)
  if m:global("stamina") > 30 and dd > 20 then pad[7] = true end
  if owner >= 5 and dd < 11 then tap(st, pad, 5) end
end

local function pens(m, st, pad)
  if m:global("pk_phase") ~= 0 then return end
  if m:global("pk_side") == 0 then
    pad[st.t % 4 < 2 and 3 or 4] = true
    if st.t % 7 == 0 then pad[6] = true end
  elseif m:global("pk_t") > 45 then
    -- watch the kicker's run-up and dive that way
    local aim = m:global("pk_aim")
    if aim ~= 0 then tap(st, pad, aim < 0 and 3 or 4) end
  end
end

function bot.buttons(st, m)
  st.t = st.t + 1
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= st.last_state then
    if state == 4 then
      st.matches = st.matches + 1
      local sc = m:global("sc")
      st.goals, st.against = st.goals + sc[1], st.against + sc[2]
    end
    if state == 3 then st.pens = st.pens + 1 end
    st.last_state = state
  end
  if state == 2 then match(m, st, pad)
  elseif state == 3 then pens(m, st, pad)
  else tap(st, pad, 5) end
  return pad
end

return bot
