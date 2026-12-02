-- A bot for Ember Fist, playing Mako: it blocks what comes (low when it must), throws Ember Shots
-- from afar, jabs up close and cancels a jab that lands into a heavy, and spends a full meter on the
-- Ember Rush. Special moves are entered as a person would: Down, Down-Forward, Forward + a button.
local bot = {}

function bot.new() return { toggle = false, queue = {}, losses = 0, was_lost = false, moves = nil, last_a = false } end
function bot.done(st, m) return m:global("state") == "ending" end

local FREE = { idle = true, walk = true, crouch = true, block = true }

local function blank() return { false, false, false, false, false, false, false, false, false } end

local function motion(st, fwd, button)
  local a, b, c = blank(), blank(), blank()
  a[4] = true
  b[4], b[fwd] = true, true
  c[fwd], c[button] = true, true
  st.queue = { blank(), a, b, c }
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local state = m:global("state")
  if state == "lost" and not st.was_lost then st.losses = st.losses + 1 end
  st.was_lost = state == "lost"
  local pad = blank()
  if state ~= "fight" or m:global("phase") ~= "fight" then
    st.queue = {}
    pad[5] = st.toggle
    return pad
  end
  if #st.queue > 0 then return table.remove(st.queue, 1) end
  st.moves = st.moves or m:global("MOVES")
  local me, foe = m:global("p1"), m:global("p2")
  local fwd, back = foe.x > me.x and 2 or 1, foe.x > me.x and 1 or 2
  local dist = math.abs(foe.x - me.x)
  -- danger: an attack on its way, or a shot flying at us
  local danger, low = false, false
  if foe.st == "attack" and foe.move ~= "" then
    local mv = st.moves[foe.move]
    if foe.mt <= mv.startup + mv.active + 2 and dist < 100 then
      danger, low = true, mv.hit == "low"
    end
  end
  local mine, shot = false, nil
  for _, p in ipairs(m:global("projs") or {}) do
    if p.owner.cpu then
      if math.abs(p.x - me.x) < 120 then shot = math.abs(p.x - me.x) end
    else
      mine = true
    end
  end
  -- a shot coming: answer it with our own, hop over it, or block it
  if shot and FREE[me.st] and not danger then
    if not mine and shot > 110 then
      motion(st, fwd, 5)
      return table.remove(st.queue, 1)
    end
    if shot > 34 and shot < 60 and dist > 60 then
      pad[3], pad[fwd] = true, true
      return pad
    end
    danger = true
  end
  if foe.st == "rush" then danger = true end
  if FREE[me.st] and danger then
    pad[back] = true
    pad[4] = low
    return pad
  end
  if me.st == "attack" then
    if (me.move == "light" or me.move == "low") and me.hit_done and not st.last_b then pad[6] = true end
    st.last_b = pad[6]
    return pad
  end
  st.last_b = false
  if not FREE[me.st] then return pad end
  if foe.st == "down" or foe.st == "ko" or foe.inv > 0 then
    pad[back] = true
    return pad
  end
  if me.meter >= 100 and dist < 90 then
    motion(st, fwd, 7)
    return table.remove(st.queue, 1)
  end
  if dist > 70 and not mine then
    motion(st, fwd, 5)
    return table.remove(st.queue, 1)
  end
  if dist <= 38 then
    if not st.last_a then pad[5] = true end
    st.last_a = pad[5]
    return pad
  end
  st.last_a = false
  pad[fwd] = true
  return pad
end

return bot
