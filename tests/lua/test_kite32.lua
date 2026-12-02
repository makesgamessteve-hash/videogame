local cart = require("kite.cart")
local kos = require("kite.os")
local settings = require("settings")
local i18n = require("i18n")
local json = require("lib.json")

local function last(m) local c = m:console(); return c[#c] end

local function tiny(code)
  return { id = "k32_test", source = "user", lang = "python", code_file = "main.py", code = code, levels = {},
           info = { title = "K32", language = "python", machine = "kite32" } }
end

describe("KITE-32", function()
  it("boots carts that ask for it, with the player's language and gore switch", function()
    local m = bs.kite_new()
    i18n.set("de")
    settings.set("gore", false)
    local ok = cart.boot(m, tiny("print(SCREEN_W, LANG, GORE)\n"))
    expect(ok).to_be(true)
    m:frame({})
    expect(last(m)).to_be("320 de False")
    expect(select(1, bs.texture_size(m:screen()))).to_be(320)
    settings.set("gore", true)
    i18n.set("en")
    local c16 = tiny("print(SCREEN_W)\n")
    c16.info.machine = nil
    cart.boot(m, c16)
    m:frame({})
    expect(last(m)).to_be("240")
  end)

  it("keeps a cart's saves in the player's files", function()
    local m = bs.kite_new()
    bs.user_remove("saves/k32_test.json")
    local c = tiny("print(load('best', 0))\nsave('best', load('best', 0) + 5)\nsave('bag', [])\n")
    cart.boot(m, c)
    m:frame({})
    expect(cart.persist(m, c)).to_be(true)
    expect(cart.persist(m, c)).to_be(false)                -- nothing new
    expect(json.decode(bs.user_read("saves/k32_test.json")).best).to_be(5)
    expect(bs.user_read("saves/k32_test.json"):find('"bag":[]', 1, true) ~= nil).to_be(true) -- still a list
    cart.boot(m, c)
    m:frame({})
    expect(last(m)).to_be("5")                       -- the next play remembers
    bs.user_write("saves/k32_test.json", "{broken")
    expect(cart.boot(m, c)).to_be(true)                    -- a broken save is ignored
    c.id = nil
    expect(cart.persist(m, c)).to_be(false)
    bs.user_remove("saves/k32_test.json")
    expect(cart.save_path({ id = "my_farm" })).to_be("saves/farm.json")
  end)

  it("runs the tour on the KITE screen with mouse and extra buttons", function()
    kos.init()
    kos.cart = assert(cart.read("kite32_tour", "sample"))
    kos.editor = require("kite.editor").new(kos.cart.code, "python")
    kos.run()
    expect(kos.view).to_be("run")
    local pad = { false, false, true, false, false, false, true, false, true }
    for _ = 1, 30 do kos.update(1 / 60, pad, false) end
    kos.update(1 / 60, { false, false, false, false, true }, false)  -- A: the vector chip
    for _ = 1, 5 do kos.update(1 / 60, { true, false, true }, false) end
    kos.draw()
    expect(kos.machine:status()).to_be("running")
    expect(kos.machine:global("mode")).to_be(1)
    expect(kos.machine:global("yaw") < 0).to_be(true)
    local story = require("story")
    story.set_teacher(true)
    kos.draw()                                               -- no "enter" button: the tour has no levels
    story.set_teacher(false)
  end)
end)
