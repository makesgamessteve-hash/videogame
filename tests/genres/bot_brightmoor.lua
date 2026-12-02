-- A bot for Brightmoor: it plays with the buttons like a person. It lays out a grid of blocks away from
-- the river (homes, shops, then industry with the power plants), puts water towers and fire stations
-- between them, adds schools, clinics and police once the town unlocks them, rebuilds what burns down,
-- and lets time run fast while it waits for money.
local bot = {}
local W, H = 48, 32
local ROAD, RES, COM, IND, PLANT, TOWER, SCHOOL, CLINIC, FIRE, POLICE, RUBBLE = 1, 2, 3, 4, 5, 7, 9, 10, 11, 12, 14
local COST = { [0] = 5, 10, 20, 20, 20, 800, 5, 300, 60, 450, 450, 500, 500, 2000 }
local NEED = { [SCHOOL] = 250, [CLINIC] = 250, [POLICE] = 250 }

function bot.new() return { t = 0, queue = nil, later = {}, done = {}, tries = 0 } end
function bot.done(st, m) return m:global("state") == "end" end

local function make_plan(m)
  local ter, river = m:global("ter"), m:global("river")
  local x0 = river[1] < W / 2 and 11 or 1
  local q, claimed = {}, {}
  local function free(x, y) return x >= 0 and x < W and y >= 0 and y < H and ter[y * W + x + 1] ~= 1 end
  local function claim(x, y)
    if not free(x, y) or claimed[y * W + x] then return false end
    claimed[y * W + x] = true
    return true
  end
  for _, r in ipairs({ 4, 3, 5, 2, 6, 1, 7 }) do
    local ry = 2 + 3 * r
    local vx = { x0, x0 + 9, x0 + 18, x0 + 27 }
    local first, last = {}, {} -- buildings: the plant before the zones, the rest after them
    local function special(list, t, x, y) if claim(x, y) then list[#list + 1] = { t, x, y } end end
    if r % 2 == 0 then special(first, PLANT, vx[4] + 8, ry + 2) end
    if r % 3 == 1 then
      for b = 1, 4 do special(last, TOWER, vx[b] + 4, ry + 1) end
      special(last, FIRE, vx[2] + 8, ry + 1)
      special(last, FIRE, vx[4] + 1, ry + 1)
    end
    if r == 3 or r == 6 then special(last, SCHOOL, vx[1] + 4, ry + 2); special(last, CLINIC, vx[2] + 4, ry + 2) end
    if r == 3 or r == 5 then special(last, POLICE, vx[1] + 8, ry + 1); special(last, POLICE, vx[3] + 4, ry + 2) end
    for x = x0, math.min(W - 1, x0 + 36) do if claim(x, ry) then q[#q + 1] = { ROAD, x, ry } end end
    for b = 1, 4 do
      for yy = ry + 1, ry + 2 do if claim(vx[b], yy) then q[#q + 1] = { ROAD, vx[b], yy } end end
    end
    for _, a in ipairs(first) do q[#q + 1] = a end
    for b = 1, 4 do
      for yy = ry + 1, ry + 2 do
        for xx = vx[b] + 1, math.min(W - 1, vx[b] + 8) do
          if claim(xx, yy) then q[#q + 1] = { ({ RES, RES, COM, IND })[b], xx, yy } end
        end
      end
    end
    for _, a in ipairs(last) do q[#q + 1] = a end
  end
  return q
end

local function press(pad, k) pad[k] = true end

function bot.buttons(st, m)
  local pad = { false, false, false, false, false, false, false, false, false }
  st.t = st.t + 1
  if st.t % 2 == 0 then return pad end -- let go between presses
  local state = m:global("state")
  if state == "title" then
    if m:global("has_save") and m:global("menu") == 0 then press(pad, 4) else press(pad, 5) end
    return pad
  end
  if state ~= "play" and state ~= "tools" and state ~= "budget" then return pad end
  if not st.queue then st.queue = make_plan(m) end
  local kind, money = m:global("kind"), m:global("money")
  if state == "budget" then
    local tax, net = m:global("tax"), m:global("net")
    if net < 0 and tax < 11 then press(pad, 2) else press(pad, 5) end
    return pad
  end
  -- what to do next: buildings the town has unlocked since, then the plan in order (locked ones wait)
  local seen = m:global("best_pop_seen")
  for i, a in ipairs(st.later) do
    if seen >= NEED[a[1]] then table.remove(st.later, i); table.insert(st.queue, 1, a); break end
  end
  while st.queue[1] and seen < (NEED[st.queue[1][1]] or 0) do st.later[#st.later + 1] = table.remove(st.queue, 1) end
  local job = st.queue[1]
  if st.t % 301 == 1 then -- rebuild what burned down
    for _, a in ipairs(st.done) do
      if kind[a[3] * W + a[2] + 1] == RUBBLE then table.insert(st.queue, 1, a) end
    end
  end
  if state == "play" and m:global("speed") ~= 3 then press(pad, 8); return pad end
  if state == "play" and m:global("net") < 0 and m:global("tax") < 11 and m:global("month") > 6 and st.t % 600 == 1 then
    press(pad, 9) -- START: raise the tax a little
    return pad
  end
  if not job then return pad end
  local t, x, y = job[1], job[2], job[3]
  local k = kind[y * W + x + 1]
  if k == t or (k ~= 0 and k ~= RUBBLE) or st.tries > 4 then
    if k == t then st.done[#st.done + 1] = job end
    table.remove(st.queue, 1)
    st.tries = 0
    return pad
  end
  if k == RUBBLE then t = 0 end
  if money < COST[t] + 250 then return pad end -- wait for taxes
  local tool = m:global("tool")
  if state == "tools" then
    local pick = m:global("tool_pick")
    if pick < t then press(pad, 4) elseif pick > t then press(pad, 3) else press(pad, 5) end
    return pad
  end
  if tool ~= t then press(pad, 6); return pad end
  local cx, cy = m:global("cur_x"), m:global("cur_y")
  if cx ~= x or cy ~= y then
    if x < cx then press(pad, 1) elseif x > cx then press(pad, 2) end
    if y < cy then press(pad, 3) elseif y > cy then press(pad, 4) end
    return pad
  end
  st.tries = st.tries + 1
  press(pad, 5)
  return pad
end

return bot
