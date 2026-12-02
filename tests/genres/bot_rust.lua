-- A bot for Rust Street: it lines up with the nearest brawler on the street's depth band, punches
-- in combos, jumps over the Foreman's shock waves, steps out of Boltcutter's charge, eats food
-- when hurt, picks up pipes and walks on when the street says GO.
local bot = {}

function bot.new() return { toggle = false, deaths = 0, was_down = false, specials = 0 } end
function bot.done(st, m) return m:global("state") == 4 end

local DEAD, DOWN, ENTER, WINDUP, STRIKE = 9, 7, 10, 2, 3

local function walk_to(pad, h, x, y, slack)
  if x < h.x - slack then pad[1] = true elseif x > h.x + slack then pad[2] = true end
  if y < h.y - 2 then pad[3] = true elseif y > h.y + 2 then pad[4] = true end
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= 1 then
    if state == 0 or state == 3 then pad[5] = st.toggle end
    return pad
  end
  local h = m:global("h")
  local down = h.state == 4 and h.hp <= 0
  if down and not st.was_down then st.deaths = st.deaths + 1 end
  st.was_down = down
  if h.state == 5 then -- holding someone: knee them, then throw
    pad[5] = st.toggle
    return pad
  end
  local cam = m:global("cam_x")
  local foes = m:global("foes")
  -- dodge: shock waves (jump) and knives or charges coming along our line (step aside)
  for _, s in ipairs(m:global("shots")) do
    if s.life > 0 and math.abs(s.y - h.y) < 9 then
      local coming = (s.x - h.x) * s.vx < 0 and math.abs(s.x - h.x) < 46
      if coming then
        if s.kind == 1 then
          if math.abs(s.x - h.x) < 30 and h.state == 0 then pad[6] = true end
        else
          pad[h.y > 140 and 3 or 4] = true
        end
        return pad
      end
    end
  end
  local near, target, best = 0, nil, math.huge
  for _, f in ipairs(foes) do
    if f.alive and f.state ~= DEAD then
      local d = math.abs(f.x - h.x) + math.abs(f.y - h.y) * 2
      if d < 30 and f.state ~= DOWN then near = near + 1 end
      if f.kind >= 4 and f.move == 1 and (f.state == WINDUP or f.state == STRIKE) and math.abs(f.y - h.y) < 26 then
        pad[h.y > 140 and 3 or 4] = true -- out of the charge's way
        return pad
      end
      if f.state ~= DOWN and f.state ~= ENTER and d < best then target, best = f, d end
    end
  end
  -- surrounded and healthy enough: the special
  if near >= 3 and h.hp > 40 and h.state == 0 and st.toggle then
    pad[7] = true
    st.specials = st.specials + 1
    return pad
  end
  -- food when hurt, a pipe when free
  for _, it in ipairs(m:global("items")) do
    if it.alive and it.x > cam and it.x < cam + 320 then
      local want = (it.kind < 2 and h.hp < h.max_hp - 30) or (it.kind == 2 and h.pipe == 0 and best > 60)
      if want and (not target or best > 40 or h.hp < 35) then
        if math.abs(it.x - h.x) < 8 and math.abs(it.y - h.y) < 5 then
          pad[5] = st.toggle
        else
          walk_to(pad, h, it.x, it.y, 4)
        end
        return pad
      end
    end
  end
  if target then
    local side = target.x >= h.x and 1 or -1
    local reach = target.kind >= 4 and 26 or 18
    local dy = target.y - h.y
    local dx = target.x - h.x
    if math.abs(dy) <= 3 and math.abs(dx) <= reach + 6 then
      if h.face ~= side then pad[side > 0 and 2 or 1] = true end
      pad[5] = st.toggle
    else
      walk_to(pad, h, target.x - side * reach, target.y, 3)
    end
    return pad
  end
  -- crates on screen
  for _, c in ipairs(m:global("crates")) do
    if c.alive and c.x > cam + 10 and c.x < cam + 310 then
      local side = c.x >= h.x and 1 or -1
      if math.abs(c.y - h.y) <= 3 and math.abs(c.x - h.x) <= 22 then
        if h.face ~= side then pad[side > 0 and 2 or 1] = true end
        pad[5] = st.toggle
      else
        walk_to(pad, h, c.x - side * 16, c.y, 3)
      end
      return pad
    end
  end
  -- nothing here: walk on (GO!)
  if not m:global("locked") then pad[2] = true end
  if h.y < 138 then pad[4] = true elseif h.y > 146 then pad[3] = true end
  return pad
end

return bot
