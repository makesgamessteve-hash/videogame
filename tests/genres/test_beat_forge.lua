-- Beat Forge (KITE assembler), played by a bot through its buttons.
local cart = require("kite.cart")

local function play(id, bot, frames, st)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Beat Forge", function()
  it("can be won: calibrated, then an A or better on every song", function()
    local bot = require("bot_beat")
    local m, st, f = play("beat_forge", bot, 40000, bot.new())
    print("beat_forge: " .. f .. " frames")
    expect(m:global("state")).to_be(5)          -- the ending
    expect(m:global("ofs")).to_be(3)            -- calibration found the bot's 3 frames
    for chart = 0, 9 do
      if st.grades[chart] then expect(st.grades[chart] >= 5).to_be(true) end -- A (5) or S (6)
    end
    for song = 0, 4 do expect(st.grades[song * 2 + 1] >= 5).to_be(true) end
    expect(st.grades[0] >= 5).to_be(true)       -- the easy chart of the first song too
    local save = m:global("_save")
    expect(save.unlocked).to_be(5)
    expect(save.won).to_be(1)
    expect(save.ofs).to_be(3)
    expect(save.g9).to_be(st.grades[9])
    expect(save.s9).to_be(st.scores[9])
    expect(f < 40000).to_be(true)
  end)

  it("lets the fire go out when nobody plays", function()
    local bot = require("bot_beat")
    local st = bot.new({ { 0, 0 } })
    st.calibrated, st.idle = true, true
    local m = play("beat_forge", bot, 3000, st)
    expect(m:global("state")).to_be(4)
    expect(m:global("failed")).to_be(1)
    expect(m:global("grade")).to_be(1)          -- F
    expect(m:global("unlocked")).to_be(1)       -- the next song stays shut
    expect(m:global("c_miss") > 5).to_be(true)
  end)
end)
