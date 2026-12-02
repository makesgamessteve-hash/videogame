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
  it("paints a road with the mouse", function()
    local m = bs.kite_new()
    assert(cart.boot(m, assert(cart.read("brightmoor", "sample"))))
    for f = 1, 12 do m:frame({ false, false, false, false, f == 3 }) end -- A on the title: a new town
    expect(m:global("state")).to_be("play")
    local cx, cy = m:global("cam_x"), m:global("cam_y")
    for x = 40, 120, 8 do m:mouse(x, 50, true); m:frame({}) end
    m:mouse(120, 50, false)
    m:frame({})
    local kind, roads = m:global("kind"), 0
    for x = cx + 2, cx + 7 do if kind[(cy + 2) * 48 + x + 1] == 1 then roads = roads + 1 end end
    expect(roads >= 5).to_be(true) -- (one tile may be water)
    expect(m:global("money") < 10000).to_be(true)
  end)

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
