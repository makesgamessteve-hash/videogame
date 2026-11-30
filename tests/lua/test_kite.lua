local cart = require("kite.cart")

local function frames(m, n, buttons)
  for _ = 1, n do m:frame(buttons or {}) end
end

describe("KITE machine", function()
  it("boots Pixel Garden and plays it", function()
    local c = assert(cart.read("pixel_garden", "sample"))
    local m = bs.kite_new()
    local ok, err, line = cart.boot(m, c)
    if not ok then error(err .. " line " .. tostring(line)) end
    frames(m, 2)
    local st, e, l, where = m:status()
    if st == "error" then error(e .. " at line " .. l .. " in " .. where) end
    local game = m:global("game")
    expect(game.started).to_be(true)
    expect(m:global("player").speed).to_be(1)
    frames(m, 120, { false, true })      -- walk right
    st, e, l, where = m:status()
    if st == "error" then error(e .. " at line " .. l .. " in " .. where) end
    expect(m:global("player").x > 16).to_be(true)
    frames(m, 10, { false, false, false, false, true })
    expect(#cart.checklist(c)).to_be(0)
  end)

  it("runs the assembler sample", function()
    local c = assert(cart.read("hello_asm", "sample"))
    local m = bs.kite_new()
    assert(cart.boot(m, c))
    frames(m, 30)
    expect(m:status()).to_be("running")
    expect(bs.texture_get(m:screen(), 0, 0)).to_be(0x1D2B53FF) -- cls(1)
  end)
end)
