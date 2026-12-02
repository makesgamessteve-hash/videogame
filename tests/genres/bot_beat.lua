-- A bot for Beat Forge. The game is assembler: its notes live in KITE RAM tables (time 22000+i,
-- lane 24000+i, hold frames 26000+i, state 28000+i), which the bot reads with m:peek. It presses a
-- lane on the exact frame its note lands and holds it until a hold's tail. Before playing it
-- calibrates, tapping 3 frames after each click, so the game's offset becomes +3.
local bot = {}

-- plan: songs to play in order, as { song, level }
function bot.new(plan)
  return { plan = plan or { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } }, step = 1, t = 0,
           calibrated = false, grades = {}, scores = {}, was = -1, idle = false }
end

function bot.done(st, m) return m:global("state") == 5 or (st.idle and m:global("state") == 4) end

local LANE_ARROW = { 1, 4, 3, 2 } -- pad slots of LEFT DOWN UP RIGHT
local LANE_LETTER = { 5, 6, 7, 8 } -- A B C D

local function tap(st, pad, i)
  if st.t % 2 == 0 then pad[i] = true end
end

function bot.buttons(st, m)
  st.t = st.t + 1
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = m:global("state")
  if state ~= st.was and state == 4 then -- a song just ended: note its grade
    local key = m:global("sel") * 2 + m:global("diff")
    st.grades[key], st.scores[key] = m:global("grade"), m:global("score")
    if m:global("failed") == 0 then st.step = st.step + 1 end
  end
  st.was = state
  if state == 0 then
    tap(st, pad, 5)
  elseif state == 1 then
    if not st.calibrated then tap(st, pad, 7); return pad end -- C: calibration
    local goal = st.plan[st.step]
    if not goal then return pad end
    local sel, diff = m:global("sel"), m:global("diff")
    if diff ~= goal[2] then tap(st, pad, 2)
    elseif sel < goal[1] then tap(st, pad, 4)
    elseif sel > goal[1] then tap(st, pad, 3)
    else tap(st, pad, 5) end
  elseif state == 2 then
    local t = m:global("cal_t") + 1 -- the frame being made
    if t % 30 == 3 and t > 30 then pad[5] = true end
    if m:global("cal_n") >= 6 then st.calibrated = true; tap(st, pad, 6) end -- B: done
  elseif state == 3 then
    if st.idle then return pad end -- a player who never presses: the fire goes out
    local now = m:global("songf") + 1 - m:global("ofs") -- "now" in the coming frame
    local keys = m:global("sel") % 2 == 0 and LANE_ARROW or LANE_LETTER
    local i, n = m:global("head"), m:global("nnotes")
    while i < n do
      local time = m:peek(22000 + i)
      if time > now then break end
      local lane, hold, s = m:peek(24000 + i), m:peek(26000 + i), m:peek(28000 + i)
      if (s == 0 and time == now) or (s == 1 and now < time + hold) then pad[keys[lane + 1]] = true end
      i = i + 1
    end
  elseif state == 4 then
    if m:global("res_t") >= 40 then tap(st, pad, 5) end
  end
  return pad
end

return bot
