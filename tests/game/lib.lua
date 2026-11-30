-- Helpers for scenario tests (`bytestorm --scenario <file>`). Scenarios run as a coroutine,
-- resumed once per frame before the game's update.
local T = {}

function T.wait(frames) coroutine.yield(math.max(0, (frames or 1) - 1)) end
function T.seconds(s) T.wait(math.floor(s * 60 + 0.5)) end

function T.hold(key, seconds)
  bs.inject_key(key, true)
  T.seconds(seconds)
  bs.inject_key(key, false)
  T.wait(1)
end

function T.press(key)
  bs.inject_key(key, true)
  T.wait(1)
  bs.inject_key(key, false)
  T.wait(1)
end

function T.expect(cond, msg)
  if not cond then error("expectation failed: " .. (msg or "?"), 2) end
end

function T.near(a, b, eps, msg)
  T.expect(math.abs(a - b) <= (eps or 1e-6), (msg or "") .. string.format(" (%g vs %g)", a, b))
end

-- Screenshots go to $BS_SHOTS if set (CI uploads them), otherwise nowhere.
function T.shot(name)
  local dir = os.getenv("BS_SHOTS")
  if dir then bs.screenshot(dir .. "/" .. name .. ".png") end
end

return T
