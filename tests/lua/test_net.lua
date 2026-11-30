local progress = require("progress")
local audience = require("net.audience")
local night = require("net.night")
local shop = require("net.shop")
local cart = require("kite.cart")

describe("progress", function()
  it("saves, loads and buys", function()
    progress.reset()
    local d = progress.get()
    expect(d.day).to_be(1)
    d.coins = 20
    expect(progress.buy("decor_plant", 15)).to_be(true)
    expect(progress.buy("decor_plant", 15)).to_be(false)   -- already owned
    expect(progress.buy("decor_lamp", 30)).to_be(false)    -- too expensive
    progress.save()
    progress.data = nil
    expect(progress.owns("decor_plant")).to_be(true)
    expect(shop.theme_unlocked("dungeon")).to_be(true)
    expect(shop.theme_unlocked("space")).to_be(false)
    progress.get().coins = 100
    expect(shop.buy(shop.items[5])).to_be(true)
    expect(shop.theme_unlocked("space")).to_be(true)
  end)
end)

describe("audience", function()
  it("thinks like each personality", function()
    local st = { seed = 1, dir = { 1, 0 } }
    local player = { x = 0, y = 0 }
    local things = { { alive = true, kind = "loot", x = 50, y = 0 }, { alive = true, kind = "enemy", x = 0, y = 10 },
                     { alive = false, kind = "loot", x = 1, y = 1 } }
    expect(audience.think("collector", st, player, things)[2]).to_be(true)
    local f = audience.think("fighter", st, player, things)
    expect(f[4] and f[5]).to_be(true)
    expect(audience.think("speedrunner", st, player, things, { 0, -40 })[3]).to_be(true)
    st.stuck = true
    audience.think("explorer", st, player, things)
    expect(st.stuck).to_be(false)
    local idle = 0
    for _ = 1, 100 do if not audience.think("casual", st, player, {})[1] and not audience.think("casual", st, player, {})[2] then idle = idle + 1 end end
    expect(idle > 0).to_be(true)
  end)

  it("reviews plays", function()
    local bot = { name = "X" }
    expect(audience.review(bot, { ok = false, err = "boom", line = 3 }).key).to_be("review.crash")
    expect(audience.review(bot, { ok = false }).params.error).to_be("?")
    expect(audience.review(bot, { ok = true, won = true, max_level = 1, score = 9, deaths = 0, moved = true }).stars).to_be(5)
    expect(audience.review(bot, { ok = true, max_level = 1, score = 6, deaths = 0, moved = true }).key).to_be("review.loot")
    expect(audience.review(bot, { ok = true, max_level = 0, score = 0, deaths = 4, moved = true }).key).to_be("review.hard")
    expect(audience.review(bot, { ok = true, max_level = 0, score = 0, deaths = 0, moved = false }).key).to_be("review.boring")
    local coins, fans = audience.rewards({ { stars = 5 }, { stars = 1 } })
    expect(coins).to_be(5)
    expect(fans).to_be(1)
  end)

  it("plays a real cart and reports crashes as bugs", function()
    local c = assert(cart.read("dungeon_dash", "sample"))
    local job = audience.start(c)
    local steps = 0
    while not audience.step(job, 500) do steps = steps + 1 end
    expect(#job.results).to_be(#audience.bots)
    local broken = assert(cart.read("pixel_garden", "sample"))
    broken.code = "def update():\n    x = 1 / 0\n"
    local bj = audience.start(broken)
    while not audience.step(bj, 500) do end
    expect(bj.results[1].bug).to_be(true)
    local bad = assert(cart.read("pixel_garden", "sample"))
    bad.code = "x = ("
    local cj = audience.start(bad)
    while not audience.step(cj, 500) do end
    expect(cj.results[1].key).to_be("review.crash")
  end)
end)

describe("night", function()
  it("publishes, simulates and pays out", function()
    progress.reset()
    local c = assert(cart.read("pixel_garden", "sample"))
    expect(night.publish(c)).to_be(true)
    expect(night.publish(c)).to_be(true)          -- already queued
    local incomplete = { id = "x", source = "user", info = {}, levels = {} }
    expect(night.publish(incomplete)).to_be(false)
    progress.get().pending[#progress.get().pending + 1] = { id = "missing_cart", source = "user" }
    expect(night.start()).to_be(1)
    expect(night.progress()).to_be(0)
    while not night.step(400) do expect(night.progress() <= 1).to_be(true) end
    expect(night.finish()).to_be(5)
    local d = progress.get()
    expect(d.day).to_be(2)
    expect(night.stars(d.published[1]) > 0).to_be(true)
    expect(night.stars({ reviews = {} })).to_be(0)
    expect(night.start()).to_be(0)
    expect(night.progress()).to_be(1)
    expect(night.step(10)).to_be(true)
  end)
end)

describe("Net app", function()
  it("publishes, lists games and shops", function()
    local app = require("kite.apps.net")
    local cv = bs.texture_new(480, 270)
    local function tap(x, y) app.update(0, { x = x, y = y, pressed = true, down = true }) end
    progress.reset()
    progress.get().coins = 40
    app.open(nil)
    app.draw(cv)
    tap(10, 205)                                   -- no cart: nothing happens
    local c = assert(cart.read("pixel_garden", "sample"))
    app.open(c)
    app.draw(cv)
    tap(10, 205)
    expect(#progress.get().pending).to_be(1)
    progress.get().published[1].reviews = { { name = "A", stars = 4, key = "review.fun", params = { level = 1 } },
                                            { name = "B", stars = 1, key = "review.crash", params = { line = 1, error = "x" }, bug = true } }
    tap(110, 25)                                   -- games tab
    tap(10, 46)
    app.draw(cv)
    tap(10, 200)                                   -- empty row
    tap(210, 25)                                   -- shop
    tap(10, 46)                                    -- buy the first item
    tap(10, 46)                                    -- already owned
    tap(10, 300)                                   -- no item
    app.draw(cv)
    app.update(0, { x = 0, y = 0, pressed = false })
    local empty = { info = { things = {} }, levels = {} }
    app.open(empty)
    app.tab = "publish"
    tap(10, 205)
    expect(app.notice).to_be(require("i18n").t("net.not_ready"))
  end)
end)
