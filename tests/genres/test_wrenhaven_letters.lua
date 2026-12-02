-- Wrenhaven Letters, read by a bot with the buttons, the way a person would.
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

local function with_plan(plan)
  local bot = require("bot_wrenhaven")
  return { new = function() return bot.new(plan) end, buttons = bot.buttons, done = bot.done }
end

describe("Wrenhaven Letters", function()
  it("reaches the best ending: Hedda and Mira at the bridge", function()
    local m, st, f = play("wrenhaven_letters", with_plan(require("bot_wrenhaven").BEST), 20000)
    print("wrenhaven_letters: " .. f .. " frames, " .. st.pages .. " pages, " .. #st.picked .. " choices")
    expect(m:global("state")).to_be(4)
    expect(m:global("ending")).to_be(1)
    expect(m:global("rel")[1] >= 3).to_be(true) -- Hedda trusts the clerk
    expect(m:global("rel")[3] >= 2).to_be(true) -- and so does Mira
    expect(m:global("_save").endings[1]).to_be(1)
    expect(m:global("_save").chap).to_be(5)
    expect(#st.picked).to_be(15)
  end)

  it("a careless clerk takes another path to another ending", function()
    local m, st = play("wrenhaven_letters", with_plan(require("bot_wrenhaven").CARELESS), 20000)
    expect(m:global("state")).to_be(4)
    expect(m:global("ending")).to_be(2)
    expect(st.seen.o_c5_together).to_be(nil) -- Hedda never trusted this clerk enough to be asked
    expect(st.seen.o_c5_bell).to_be(nil)     -- and Elias was never told
    expect(m:global("rel")[1] < 0).to_be(true)
  end)

  it("keeps the chapter and the backlog", function()
    local m = bs.kite_new()
    local c = assert(cart.read("wrenhaven_letters", "sample"))
    assert(cart.boot(m, c))
    local function press(k) local p = {}; p[k] = true; m:frame(p); m:frame({}) end
    m:frame({})
    press(5)                                     -- new story: the chapter card
    for _ = 1, 30 do m:frame({}) end
    press(5)                                     -- the first page
    for _ = 1, 8 do press(5) end                 -- read a few pages
    expect(m:global("state")).to_be(1)
    local n = m:global("log_n")
    expect(n >= 4).to_be(true)
    press(3)                                     -- UP opens the backlog
    expect(m:global("state")).to_be(5)
    press(3)
    expect(m:global("log_off")).to_be(1)
    press(6)                                     -- B goes back to reading
    expect(m:global("state")).to_be(1)
    expect(m:global("_save").chap).to_be(1)
    expect(m:global("_save").pc).to_be(0)
  end)

  it("is a Blocks program the editor opens, shows and turns into Python", function()
    local c = assert(cart.read("wrenhaven_letters", "sample"))
    expect(c.lang).to_be("blocks")
    local e = require("kite.blocks.editor").new(c.code, c.info)
    e:draw(bs.texture_new(480, 270))
    e:toggle_python()
    expect(e.compile_error).to_be(nil)
    expect(e.compiled.code:find('sc_s.append("p1")', 1, true) ~= nil).to_be(true)
    e:draw(bs.texture_new(480, 270))
  end)

  it("keeps every line short and in both languages", function()
    local info = require("lib.json").decode(bs.read("carts/wrenhaven_letters/cart.json"))
    local n = 0
    for k, v in pairs(info.strings.en) do
      expect(info.strings.de[k] ~= nil).to_be(true, k)
      expect(utf8.len(v) <= 37 and utf8.len(info.strings.de[k]) <= 37).to_be(true, k)
      n = n + 1
    end
    expect(n > 600).to_be(true)
  end)
end)
