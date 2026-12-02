-- Brightmoor, played by a bot through its buttons, the way a person would.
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

describe("Brightmoor", function()
  it("can be won: a town of 2,000 citizens with a positive budget", function()
    local m, st, f = play("brightmoor", require("bot_brightmoor"), 16000)
    print("brightmoor: " .. f .. " frames, month " .. m:global("month") .. ", pop " .. m:global("pop") ..
          ", money " .. m:global("money"))
    expect(m:global("result")).to_be("won")
    expect(m:global("pop") >= 2000).to_be(true)
    expect(m:global("net") >= 0).to_be(true)
    expect(m:global("tier")).to_be(2)
    expect(m:global("_save").best >= 2000).to_be(true)
    expect(m:global("_save").wins).to_be(1)
  end)
end)
