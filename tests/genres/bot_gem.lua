-- A bot for Gem Cascade: it reads the board, tries every swap and clicks the best one with the mouse
-- (two clicks: pick a gem, then its neighbour). It likes big matches, specials, stones and the
-- cells under relics.
local bot = {}
local BX, BY = 96, 40

function bot.new() return { toggle = false, clicks = nil, losses = 0, moves = 0 } end
function bot.done(st, m) return m:global("state") == 9 end

-- length of the run of colour v through cell i (0-based) in direction (dx, dy)
local function run(b, i, dx, dy)
  local v = b[i + 1]
  local x, y, n = i % 8, i // 8, 1
  local cells = { i }
  for _, s in ipairs({ -1, 1 }) do
    local cx, cy = x + dx * s, y + dy * s
    while cx >= 0 and cx < 8 and cy >= 0 and cy < 8 and b[cy * 8 + cx + 1] == v do
      n = n + 1
      cells[#cells + 1] = cy * 8 + cx
      cx, cy = cx + dx * s, cy + dy * s
    end
  end
  return n, cells
end

local function value(m, b, a, c)
  local spec, stone = m:global("spec"), m:global("stone")
  local va, vc = b[a + 1], b[c + 1]
  if va == 7 or vc == 7 or va < 0 or vc < 0 then return nil end
  if va == 6 or vc == 6 then return 40 end
  b[a + 1], b[c + 1] = vc, va
  local score, cleared = 0, {}
  for _, i in ipairs({ a, c }) do
    if b[i + 1] < 6 then
      for _, d in ipairs({ { 1, 0 }, { 0, 1 } }) do
        local n, cells = run(b, i, d[1], d[2])
        if n >= 3 then
          score = score + n + (n == 4 and 8 or 0) + (n >= 5 and 30 or 0)
          for _, k in ipairs(cells) do cleared[k] = true end
        end
      end
    end
  end
  b[a + 1], b[c + 1] = va, vc
  if score == 0 then return nil end
  for k in pairs(cleared) do
    if stone[k + 1] == 1 then score = score + 10 end
    if spec[k + 1] > 0 then score = score + 6 end
    for y = k // 8 - 1, 0, -1 do                -- a relic above this cell drops a row
      if b[y * 8 + k % 8 + 1] == 7 then score = score + 8 + y end
    end
    score = score + (k // 8) * 0.1
  end
  return score
end

function bot.best(m)
  local b = m:global("board")
  local best, ba, bc = -1, nil, nil
  for i = 0, 63 do
    local next_to = {}
    if i % 8 < 7 then next_to[#next_to + 1] = i + 1 end
    if i < 56 then next_to[#next_to + 1] = i + 8 end
    for _, j in ipairs(next_to) do
      local v = value(m, b, i, j)
      if v and v > best then best, ba, bc = v, i, j end
    end
  end
  return ba, bc
end

local function at(i) return BX + (i % 8) * 16 + 8, BY + (i // 8) * 16 + 8 end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state == 2 then
    if not st.clicks then
      local a, c = bot.best(m)
      st.moves = st.moves + 1
      local ax, ay = at(a)
      local cx, cy = at(c)
      st.clicks = { { ax, ay, true }, { ax, ay, false }, { cx, cy, true }, { cx, cy, false } }
    end
    local c = table.remove(st.clicks, 1)
    m:mouse(c[1], c[2], c[3])
    if #st.clicks == 0 then st.clicks = nil end
    return pad
  end
  st.clicks = nil
  m:mouse(0, 0, false)
  if state == 8 and st.toggle then st.losses = st.losses + 1 end
  pad[5] = st.toggle
  return pad
end

return bot
