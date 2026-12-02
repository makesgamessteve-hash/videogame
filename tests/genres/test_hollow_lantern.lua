-- Hollow Lantern, played by a bot with the mouse, the way a person would.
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

describe("Hollow Lantern", function()
  it("falls down the dark stair without a light, and the autosave keeps the key", function()
    local bot = require("bot_lantern")
    local steps = { { "talk", "odran", { "q_key", "q_bye" } }, { "go", "door0" }, { "go", "to_light" },
                    { "item", "key", "tower_door" }, { "use", "tower_door" } }
    local m = play("hollow_lantern", { new = function() return bot.new(steps) end, buttons = bot.buttons,
                                       done = function(st, mm) return mm:global("falls") > 0 end }, 3000)
    expect(m:global("falls")).to_be(1)
    expect(m:global("state")).to_be("fell")
    -- a new machine continues the saved game
    expect(cart.persist(m, cart.read("hollow_lantern", "sample"))).to_be(true)
    local m2 = bs.kite_new()
    assert(cart.boot(m2, assert(cart.read("hollow_lantern", "sample"))))
    m2:frame({}); m2:frame({ false, false, false, false, true }); m2:frame({})
    expect(m2:global("state")).to_be("play")
    expect(m2:global("scene")).to_be(6)
    expect(m2:global("flags").unlocked).to_be(1)
  end)

  it("can be won: the bot walks the whole solution and the lantern burns again", function()
    local m, st, f = play("hollow_lantern", require("bot_lantern"), 20000)
    print("hollow_lantern: " .. f .. " frames, " .. st.clicks .. " clicks, " .. m:global("acts") .. " actions")
    expect(m:global("state")).to_be("end")
    expect(m:global("hints")).to_be(0)
    expect(m:global("flags").lens_in).to_be(1)
    expect(m:global("_save").wins >= 1).to_be(true)
    expect(m:global("_save").best > 0).to_be(true)
    expect(m:global("_save").game).to_be(0) -- the finished game is no longer offered to continue
  end)
end)
