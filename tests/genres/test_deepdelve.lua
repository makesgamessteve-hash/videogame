-- Deepdelve, played by a bot through its buttons, the way a person would.
local cart = require("kite.cart")

local function play(id, bot, frames)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  m:budget(1200000) -- the game must stay well inside the KITE-32's 2,000,000 steps a frame
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Deepdelve", function()
  it("can be won: five generated floors, the Guardian and the Ember Heart", function()
    local m, st, f = play("deepdelve", require("bot_deepdelve"), 12000)
    local w = m:global("app_world")
    print("deepdelve: " .. f .. " frames, " .. st.deaths .. " deaths, turn " .. w[15] .. ", score " .. w[5][14])
    expect(w[2]).to_be(4)                       -- won
    expect(w[3]).to_be(5)                       -- on the last floor
    expect(st.deaths <= 4).to_be(true)
    expect(w[5][13] >= 15).to_be(true)          -- foes slain on the way
    expect(m:global("_save").best // 10000).to_be(6)   -- the best result says: the Heart
  end)
end)
