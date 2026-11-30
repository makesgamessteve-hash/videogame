local i18n = require("i18n")

describe("i18n", function()
  it("has the same keys in every language", function()
    local en = i18n.keys("en")
    expect(#en > 0).to_be(true)
    for _, lang in ipairs(i18n.languages) do
      local keys = i18n.keys(lang)
      expect(table.concat(keys, ",")).to_be(table.concat(en, ","))
      for _, k in ipairs(keys) do
        i18n.set(lang)
        expect(i18n.t(k):find("^%[") == nil).to_be(true)
      end
    end
  end)

  it("uses the same placeholders in every language", function()
    for _, k in ipairs(i18n.keys("en")) do
      local function holes(lang)
        i18n.set(lang)
        local out = {}
        for h in i18n.t(k):gmatch("{(%w+)}") do out[#out + 1] = h end
        table.sort(out)
        return table.concat(out, ",")
      end
      expect(holes("de")).to_be(holes("en"))
    end
    i18n.set("en")
  end)

  it("detects languages", function()
    expect(i18n.detect("de")).to_be("de")
    expect(i18n.detect("fr")).to_be("en")
    expect(i18n.set("xx")).to_be(false)
    expect(#i18n.keys("xx")).to_be(0)
  end)

  it("translates with placeholders and fallbacks", function()
    i18n.set("de")
    expect(i18n.lang()).to_be("de")
    expect(i18n.t("hud.coins", { n = 3 })).to_be("Münzen: 3")
    expect(i18n.t("hud.coins")).to_be("Münzen: {n}")
    expect(i18n.t("hud.coins", { other = 1 })).to_be("Münzen: {n}")
    expect(i18n.t("no.such.key")).to_be("[no.such.key]")
    expect(i18n.next_language()).to_be("en")
    i18n.set("en")
    expect(i18n.next_language()).to_be("de")
  end)
end)

describe("error messages", function()
  it("are translated to German when there is a pattern", function()
    local i18n = require("i18n")
    i18n.set("de")
    expect(i18n.error("Expected ';' here")).to_be("Hier fehlt ';'")
    expect(i18n.error("f() needs 2 argument(s) but got 1")).to_be("f() braucht 2 Argument(e), bekam aber 1")
    expect(i18n.error("Something brand new")).to_be("Something brand new")
    i18n.set("en")
    expect(i18n.error("Expected ';' here")).to_be("Expected ';' here")
  end)
end)
