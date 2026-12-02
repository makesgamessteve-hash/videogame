-- Ember Fist, played by a bot through its buttons, the way a person would.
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

describe("Ember Fist", function()
  it("can be won: the arcade ladder of three fighters and Volkar", function()
    local bot = require("bot_fist")
    local seen = {}
    local watch = {
      new = bot.new,
      done = bot.done,
      buttons = function(st, m)
        local p1 = m:global("p1")
        if p1 and p1.move ~= "" then seen[p1.move] = true end
        if p1 and p1.st == "block" then seen.block = true end
        return bot.buttons(st, m)
      end,
    }
    local m, st, f = play("ember_fist", watch, 30000)
    expect(m:global("state")).to_be("ending")
    expect(st.losses <= 2).to_be(true)
    expect(m:global("p2").name).to_be("Volkar")
    -- the moves a person would use: specials by direction sequence, cancels into heavies, the super
    expect(seen.fireball and seen.heavy and seen.light and seen.block and seen.super).to_be(true)
    local save = m:global("_save")
    expect(save.clears).to_be(1)
    expect(save.cleared[1]).to_be(2)
    expect(save.best > 0).to_be(true)
    expect(f < 30000).to_be(true)
  end)

  it("is lost when you just stand there", function()
    local idle = {
      new = function() return { toggle = false } end,
      buttons = function(st, m)
        st.toggle = not st.toggle
        local fighting = m:global("state") == "fight"
        return { false, false, false, false, st.toggle and not fighting, false, false, false, false }
      end,
      done = function(_, m) return m:global("state") == "lost" end,
    }
    local m, _, f = play("ember_fist", idle, 12000)
    expect(m:global("state")).to_be("lost")
    expect(m:global("p2").wins).to_be(2)
    expect(f < 12000).to_be(true)
  end)
end)
