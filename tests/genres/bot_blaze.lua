-- A bot for Blaze Barrage. The game is assembler, so its bullets and enemies live in KITE RAM
-- tables; the bot reads them with m:peek (positions are in subpixels, 16 per pixel). Each frame
-- it tries the nine stick directions, looks a few frames ahead, and flies the safest one that
-- keeps it under a target. It fires all the time and bombs when a hit cannot be dodged.
local bot = {}

function bot.new() return { toggle = false, deaths = 0, was_dead = false, bombs_used = 0 } end
function bot.done(st, m) return m:global("state") == 3 end

local LOOK = 14

local function read_bullets(m, px, py)
  local list = {}
  for i = 0, 119 do
    if m:peek(3800 + i) ~= 0 then
      local x, y = m:peek(3000 + i) / 16, m:peek(3200 + i) / 16
      if math.abs(x - px) < 90 and math.abs(y - py) < 90 then
        list[#list + 1] = { x, y, m:peek(3400 + i) / 16, m:peek(3600 + i) / 16 }
      end
    end
  end
  return list
end

local function read_enemies(m)
  local list = {}
  for i = 0, 23 do
    local k = m:peek(2500 + i)
    if k ~= 0 then
      list[#list + 1] = { m:peek(2000 + i) / 16, m:peek(2100 + i) / 16, m:peek(2200 + i) / 16, m:peek(2300 + i) / 16, k }
    end
  end
  return list
end

-- Danger of flying (dx, dy) per frame for LOOK frames from (px, py).
local function danger(px, py, dx, dy, bullets, enemies)
  local d = 0
  local x, y = px, py
  for t = 1, LOOK do
    x = math.max(8, math.min(312, x + dx))
    y = math.max(22, math.min(170, y + dy))
    local w = (LOOK + 2 - t)
    for _, b in ipairs(bullets) do
      local bx, by = b[1] + b[3] * t, b[2] + b[4] * t
      local ex, ey = math.abs(bx - x), math.abs(by - y)
      if ex < 5 and ey < 5 then d = d + 1000 * w
      elseif ex < 9 and ey < 9 then d = d + 30 * w end
    end
    for _, e in ipairs(enemies) do
      local ex, ey = math.abs(e[1] + e[3] * t - x), math.abs(e[2] + e[4] * t - y)
      if ex < 16 and ey < 16 then d = d + 800 * w end
    end
  end
  return d, x, y
end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= 1 then
    pad[5] = st.toggle
    return pad
  end
  local dead = m:global("dead")
  if dead > 0 and not st.was_dead then st.deaths = st.deaths + 1 end
  st.was_dead = dead > 0
  pad[5] = true
  if dead > 0 then return pad end
  local px, py = m:global("px"), m:global("py")
  local bullets, enemies = read_bullets(m, px, py), read_enemies(m)
  -- where to be: under the core, or under the lowest enemy on screen, or near a capsule
  local tx, ty = 160, 150
  if m:global("boss_on") == 1 then
    tx = m:global("boss_x") / 16
    ty = 158
  else
    local best = -1
    for _, e in ipairs(enemies) do
      if e[2] > 0 and e[2] < 140 and e[1] > 10 and e[1] < 310 and e[2] > best then best, tx = e[2], e[1] end
    end
  end
  for i = 0, 7 do
    if m:peek(5020 + i) ~= 0 then
      local cx, cy = m:peek(5000 + i) / 16, m:peek(5010 + i) / 16
      if cy > 40 then tx, ty = cx, math.max(cy, 100) end
    end
  end
  local best, bx, by, bd = math.huge, 0, 0, math.huge
  for dy = -2, 2, 2 do
    for dx = -2, 2, 2 do
      local d, x, y = danger(px, py, dx, dy, bullets, enemies)
      local cost = d + math.abs(x - tx) * 2 + math.abs(y - ty) * 1.5
      if cost < best then best, bx, by, bd = cost, dx, dy, d end
    end
  end
  if bx < 0 then pad[1] = true elseif bx > 0 then pad[2] = true end
  if by < 0 then pad[3] = true elseif by > 0 then pad[4] = true end
  -- a hit within the next frames whatever we do: bomb
  if bd >= 1000 * (LOOK - 1) and m:global("bombs") > 0 and m:global("invul") == 0 and st.toggle then
    pad[6] = true
    st.bombs_used = st.bombs_used + 1
  end
  return pad
end

return bot
