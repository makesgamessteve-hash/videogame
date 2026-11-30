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
