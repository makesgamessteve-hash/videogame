-- Pitch Rush, played by a bot through its buttons, the way a person would.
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

describe("Pitch Rush", function()
  it("can be won: quarter-final, semi-final and final", function()
    local m, st, f = play("pitch_rush", require("bot_pitch"), 52000)
    expect(m:global("state")).to_be(5)
    expect(m:global("champion")).to_be(m:global("my_team"))
    expect(st.matches).to_be(3)
    expect(st.goals > st.against).to_be(true)
    local save = m:global("_save")
    expect(save.cups).to_be(1)       -- the trophy count
    expect(save.best).to_be(4)       -- the best run: cup winners
    expect(f < 52000).to_be(true)
  end)

  it("knocks you out when you do not play", function()
    local idle = {
      new = function() return { t = 0 } end,
      buttons = function(st, m)
        st.t = st.t + 1
        local menu = m:global("state") ~= 2 and m:global("state") ~= 3
        return { false, false, false, false, menu and st.t % 2 == 0 }
      end,
      done = function(_, m) return m:global("state") == 6 end,
    }
    local m = play("pitch_rush", idle, 20000)
    expect(m:global("state")).to_be(6)
    expect(m:global("round_")).to_be(0)
    expect(m:global("_save").cups).to_be(nil)
  end)
end)
