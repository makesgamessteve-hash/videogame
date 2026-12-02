-- Bastion Path (KITE Scheme): a bot builds and upgrades towers and holds all four maps.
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

describe("Bastion Path", function()
  it("can be won: 24 waves on four maps", function()
    local m, st, f = play("bastion_path", require("bot_bastion"), 16000)
    print("bastion path: frames " .. f .. ", losses " .. st.losses)
    expect(m:global("state")).to_be("victory")
    expect(m:global("kills") > 100).to_be(true)
    local best = m:global("_save").best
    for i = 1, 4 do expect(best[i] > 0).to_be(true) end
    expect(f < 16000).to_be(true)
  end)

  it("keeps its strings short and in both languages", function()
    local info = json.decode(bs.read("carts/bastion_path/cart.json"))
    for k, v in pairs(info.strings.en) do
      expect(info.strings.de[k] ~= nil).to_be(true)
      expect(utf8.len(v) <= 36 and utf8.len(info.strings.de[k]) <= 36).to_be(true)
    end
  end)
end)
