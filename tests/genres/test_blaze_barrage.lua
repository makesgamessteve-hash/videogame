-- Blaze Barrage (KITE assembler), played by a bot through its buttons.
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

describe("Blaze Barrage", function()
  it("can be won: three stages and their cores", function()
    local m, st, f = play("blaze_barrage", require("bot_blaze"), 20000)
    expect(m:global("state")).to_be(3)
    expect(m:global("stage")).to_be(3)
    expect(m:global("kills") > 60).to_be(true)
    expect(m:global("score") > 15000).to_be(true)
    expect(m:global("_save").hi).to_be(m:global("score"))
    expect(m:global("_save").wins).to_be(1)
    expect(f < 20000).to_be(true)
  end)
end)
