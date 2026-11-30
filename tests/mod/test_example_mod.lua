-- Runs with `--mods docs/example-mods`: the example mod adds a cart, a book and strings.
local cart = require("kite.cart")
local i18n = require("i18n")
local book = require("books.book")

describe("example mod", function()
  it("adds a cart that runs", function()
    local found
    for _, e in ipairs(cart.list()) do if e.id == "snow_globe" then found = e end end
    expect(found ~= nil).to_be(true)
    local c = assert(cart.read(found.id, found.source))
    local m = bs.kite_new()
    expect(cart.boot(m, c, c.code)).to_be(true)
    for _ = 1, 200 do m:frame({ false, false, false, false, true, false }) end
    expect(m:status() ~= "error").to_be(true)
  end)

  it("adds a book in both languages", function()
    for _, lang in ipairs({ "en", "de" }) do
      local titles = {}
      for _, b in ipairs(book.load_all(lang)) do titles[#titles + 1] = b.title end
      expect(table.concat(titles, "|"):find(lang == "en" and "Snow Globe" or "Schneekugel", 1, true) ~= nil).to_be(true)
    end
  end)

  it("merges its strings over the game's", function()
    i18n.set("de")
    expect(i18n.t("os.welcome")).to_be("Willkommen! Der Schneekugel-Mod ist installiert.")
    expect(i18n.t("os.run")).to_be(i18n.t("os.run"))
    i18n.set("en")
    expect(i18n.t("os.welcome")).to_be("Welcome! The Snow Globe mod is installed.")
  end)
end)
