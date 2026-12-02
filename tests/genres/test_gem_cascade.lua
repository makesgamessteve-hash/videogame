-- Gem Cascade (KITE Blocks): a bot swaps gems through all twenty levels.
local cart = require("kite.cart")
local json = require("lib.json")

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

describe("Gem Cascade", function()
  it("can be won: twenty levels of points, stones and relics", function()
    local m, st, f = play("gem_cascade", require("bot_gem"), 32000)
    print("gem cascade: frames " .. f .. ", moves " .. st.moves .. ", losses " .. st.losses)
    expect(m:global("state")).to_be(9)
    local stars = m:global("_save").stars
    expect(#stars).to_be(20)
    for i = 1, 20 do expect(stars[i] >= 1).to_be(true) end
    expect(m:global("total") >= 20).to_be(true)
  end)

  it("is a Blocks program the editor opens, shows and turns into Python", function()
    local c = assert(cart.read("gem_cascade", "sample"))
    expect(c.lang).to_be("blocks")
    local e = require("kite.blocks.editor").new(c.code, c.info)
    expect(#e.program.scripts > 20).to_be(true)
    expect(#e:functions() > 20).to_be(true)
    e:draw(bs.texture_new(480, 270))
    e:toggle_python()
    expect(e.compile_error).to_be(nil)
    expect(e.compiled.code:find("def find_matches():", 1, true) ~= nil).to_be(true)
    e:draw(bs.texture_new(480, 270))
  end)

  it("keeps its strings short and in both languages", function()
    local info = json.decode(bs.read("carts/gem_cascade/cart.json"))
    for k, v in pairs(info.strings.en) do
      expect(info.strings.de[k] ~= nil).to_be(true)
      expect(utf8.len(v) <= 37 and utf8.len(info.strings.de[k]) <= 37).to_be(true)
    end
  end)
end)
