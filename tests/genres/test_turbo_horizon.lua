-- Turbo Horizon, played by a bot through its buttons, the way a person would.
local cart = require("kite.cart")

local function play(id, bot, frames)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Turbo Horizon", function()
  it("can be won: three tracks, three laps each, and the championship", function()
    local m, st, f = play("turbo_horizon", require("bot_turbo"), 20000)
    expect(m:global("state")).to_be(6)
    expect(st.timeups).to_be(0)
    expect(m:global("stand")[1]).to_be(7) -- you lead the final standings
    expect(m:global("pts")[8] >= 24).to_be(true)
    local save = m:global("_save")
    expect(save.champs).to_be(1)
    expect(save.best0 > 0 and save.best1 > 0 and save.best2 > 0).to_be(true)
    expect(f < 20000).to_be(true)
  end)

  it("runs out of time when you never reach a checkpoint", function()
    local idle = {
      new = function() return { toggle = false } end,
      buttons = function(st, m)
        st.toggle = not st.toggle
        local race = m:global("state") ~= 3
        return { false, false, false, false, race and st.toggle, false, false, false, false }
      end,
      done = function(_, m) return m:global("state") == 8 end,
    }
    local m, _, f = play("turbo_horizon", idle, 4000)
    expect(m:global("state")).to_be(8)
    expect(m:global("time_left")).to_be(0)
    expect(f < 4000).to_be(true)
  end)
end)
