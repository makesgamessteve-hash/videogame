-- Rust Street (KITE C), played by a bot through its buttons.
local cart = require("kite.cart")

local function play(id, bot, frames, setup)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  if setup then setup(m) end
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Rust Street", function()
  it("can be won: three streets and their bosses", function()
    local m, st, f = play("rust_street", require("bot_rust"), 32000)
    expect(m:global("state")).to_be(4)
    expect(m:global("stage")).to_be(3)
    local h = m:global("h")
    expect(h.kills >= 40).to_be(true)
    expect(st.deaths <= 3).to_be(true)
    expect(m:global("_save").best).to_be(h.score)
    expect(m:global("_save").won).to_be(1)
    expect(f < 32000).to_be(true)
  end)

  it("spills no blood while GORE is off", function()
    local m = play("rust_street", require("bot_rust"), 2500, function(m) m:set_global("GORE", 0) end)
    expect(m:global("h").kills > 0).to_be(true)
    for _, s in ipairs(m:global("splats")) do expect(s.life).to_be(0) end
  end)
end)
