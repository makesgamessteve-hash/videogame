-- A bot for Rooftop Runner: it holds right and jumps over gaps, walls, spikes and enemies,
-- keeping A held while it rises so it gets the full jump.
local bot = {}
local TILE, ROWS = 16, 11
local SOLID = { [1] = true, [2] = true, [3] = true, [4] = true }

function bot.new() return { toggle = false, holding = false } end
function bot.done(st, m) return m:global("state") == "won" end

function bot.buttons(st, m)
  st.toggle = not st.toggle
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= "run" then
    pad[5] = st.toggle
    st.holding = false
    return pad
  end
  local grid, cols = m:global("grid"), m:global("cols")
  local function tile(x, y)
    local tx, ty = math.floor(x / TILE), math.floor(y / TILE)
    if tx < 0 or tx >= cols or ty < 0 or ty >= ROWS then return ty >= ROWS and 0 or 2 end
    return grid[tx + ty * cols + 1]
  end
  local px, py, vy = m:global("px"), m:global("py"), m:global("vy")
  local ground = m:global("on-ground")
  pad[2] = true
  local want = false
  if ground then
    local gap = not SOLID[tile(px + 16, py + 20)] and tile(px + 16, py + 20) ~= 8
    local wall = SOLID[tile(px + 22, py + 8)] or SOLID[tile(px + 22, py - 4)]
    local spikes = tile(px + 26, py + 15) == 5 or tile(px + 40, py + 15) == 5
    want = gap or wall or spikes
    -- small gaps get small hops, so we do not fly past springs and short roofs
    st.hold = 99
    if gap and not wall then
      local width = 0
      while width < 6 and not SOLID[tile(px + 16 + width * TILE, py + 20)] and tile(px + 16 + width * TILE, py + 20) ~= 8 do
        width = width + 1
      end
      local higher = SOLID[tile(px + 16 + (width + 1) * TILE, py + 2)]
      if width <= 1 and not higher then st.hold = 4 elseif width == 2 and not higher then st.hold = 9
      elseif width <= 2 then st.hold = 11 end
    end
    local spikes_soon = tile(px + 56, py + 15) == 5 or tile(px + 72, py + 15) == 5 or tile(px + 88, py + 15) == 5
    for _, t in ipairs(m:global("things")) do
      local k, dx = t[1], t[2] - px
      local near = t[6] and math.abs(t[3] - py) < 40
      if near and k == "guard" and (spikes or spikes_soon) and dx > 26 and dx < 110 then
        pad[2] = false                                  -- a guard by the spikes: let it walk away first
        want = false
        pad[1] = true
      elseif t[6] and k == "drone" and dx > -20 and dx < 90 then
        if t[3] > py - 56 then pad[2] = false; want = false end -- low: wait for it to rise
      elseif near and (k == "guard" or k == "bullet") and dx > 0 and dx < 44 then
        want = true
      end
    end
  elseif m:global("wall-dir") ~= 0 then
    want = true                                  -- stuck at a wall: jump off it and try again
  end
  if want and not st.holding then
    pad[5] = true
    st.holding = true
    st.held = 0
  elseif st.holding and vy < -0.5 and st.held < (st.hold or 99) then
    st.held = st.held + 1
    pad[5] = true                                -- keep holding for the full height
  else
    st.holding = false
  end
  return pad
end

return bot
