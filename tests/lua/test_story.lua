local story = require("story")
local progress = require("progress")
local village = require("world.village")
local outside = require("storm.outside")
local glitch = require("storm.glitchlings")
local kos = require("kite.os")
local cart = require("kite.cart")
local i18n = require("i18n")
local game = require("main")

local function step(n)
  for _ = 1, n or 1 do game.update(1 / 60); bs.input_end_step() end
end

local function fake(keys)
  keys = keys or {}
  return { down = function(k) return keys[k] == true end, pressed = function(k) return keys[k] == true end,
           look = function() return 0, 0 end, move = function() return 0, 0 end }
end

describe("campaign", function()
  it("has nine days, every text in English and German", function()
    expect(story.DAYS).to_be(9)
    for _, lang in ipairs({ "en", "de" }) do
      i18n.set(lang)
      local function has(key) expect(i18n.t(key):find("^%[") == nil).to_be(true, key) end
      for day, d in ipairs(story.campaign.days) do
        has("call." .. day)
        for _, t in ipairs(d.tasks) do has("task." .. t.id) end
        if d.night.district then has("storm.go_" .. d.night.district); has("story.saved_" .. d.night.district) end
      end
      has("storm.go_square")
      has("story.saved_square")
      for _, c in ipairs(story.campaign.challenges) do has("challenge." .. c.id) end
      for _, a in ipairs(story.campaign.achievements) do has("achievement." .. a.id) end
      for _, n in ipairs(village.npcs) do
        has("npc." .. n.id)
        for s = 1, 3 do has("npc." .. n.id .. "." .. s) end
      end
      for i = 1, 8 do has("credits." .. i) end
    end
    i18n.set("en")
  end)

  it("ticks off tasks, challenges and trophies from events", function()
    progress.reset()
    local seen
    local old = story.on_new
    story.on_new = function(list) seen = list end
    local new = story.event("opened:garden_blocks")
    expect(new[1].kind).to_be("task")
    expect(seen[1].id).to_be("open_garden")
    new = story.event("ran:garden_blocks")              -- also counts as "ran"
    expect(#new).to_be(2)                               -- the task and the "first run" trophy
    expect(story.state().events.ran).to_be(true)
    expect(#story.event("ran:garden_blocks")).to_be(0)  -- only once
    local coins = progress.get().coins
    for _, l in ipairs({ "blocks", "python" }) do story.event("ran_lang:" .. l) end
    new = story.event("ran_lang:c")
    local got
    for _, n in ipairs(new) do if n.kind == "challenge" then got = n end end
    expect(got.id).to_be("three_langs")
    expect(progress.get().coins).to_be(coins + 20)
    local tasks = story.tasks()
    expect(tasks[1].done and tasks[2].done and not tasks[3].done).to_be(true)
    expect(story.call()).to_be("grandma")
    story.on_new = old
  end)

  it("plans each night: lightning, dreams, four storms, finale and festival", function()
    progress.reset()
    local kinds = {}
    for day = 1, 9 do
      progress.get().day = day
      local t = story.tonight()
      kinds[#kinds + 1] = t.kind .. (t.district and ":" .. t.district or "")
    end
    expect(table.concat(kinds, " ")).to_be("lightning sample own storm:street storm:park storm:river storm:tower finale festival")
    progress.get().day = 5
    expect(story.storm_tonight()).to_be(true)
    expect(story.storm_district()).to_be("park")
    story.after_storm("park")
    expect(story.tonight()).to_be(nil)
    expect(story.storm_tonight()).to_be(false)
    expect(story.storm_district()).to_be("street")
    expect(story.state().events["storm_won:park"]).to_be(true)
    progress.get().day = 10
    expect(story.tonight()).to_be(nil)
    expect(story.call()).to_be(nil)
  end)

  it("finishes, starts New Game+ and keeps trophies", function()
    progress.reset()
    progress.get().day = 9
    story.finish()
    expect(story.finished()).to_be(true)
    expect(story.state().achievements.festival).to_be(true)
    story.new_game_plus()
    expect(story.finished()).to_be(false)
    expect(story.day()).to_be(1)
    expect(story.state().plus).to_be(1)
    expect(story.state().achievements.festival).to_be(true)
    expect(story.state().achievements.new_game_plus).to_be(true)
    expect(story.lightning_tonight()).to_be(true)
  end)

  it("teacher mode opens everything and jumps between days", function()
    progress.reset()
    expect(story.can_enter()).to_be(false)
    story.set_teacher(true)
    expect(story.teacher() and story.can_enter()).to_be(true)
    story.go_to_day(99)
    expect(story.day()).to_be(9)
    story.go_to_day(-3)
    expect(story.day()).to_be(1)
    story.go_to_day(4)
    expect(story.storm_district()).to_be("street")
    story.set_teacher(false)
    expect(story.teacher()).to_be(false)
  end)
end)

describe("village districts", function()
  it("every district has rifts and a start inside the village", function()
    for name, d in pairs(village.districts) do
      expect(#d.rifts >= 4).to_be(true)
      for _, r in ipairs(d.rifts) do expect(r.x > 0 and r.x < 64 and r.z > 0 and r.z < 52).to_be(true) end
      expect(d.start ~= nil).to_be(true, name)
    end
    local inside_box = function(b, x, z) return x > b.min.x and x < b.max.x and z > b.min.z and z < b.max.z and b.min.y < 1 and b.max.y > 0.1 end
    local solid = function(x, z)
      for i, b in ipairs(village.colliders()) do if i > 1 and inside_box(b, x, z) then return true end end
      return false
    end
    expect(solid(10, 41)).to_be(true)       -- the river
    expect(solid(32, 41)).to_be(false)      -- the bridge
    expect(solid(54, 8)).to_be(true)        -- the clock tower
    expect(solid(57, 30)).to_be(true)       -- the fountain
    expect(solid(66, 30) or solid(64.5, 30)).to_be(true) -- the edge of the world moved east
  end)

  it("storms happen in the chosen district", function()
    progress.reset()
    outside.start(true, 1, "park")
    expect(outside.district).to_be("park")
    expect(outside.rifts).to_be(village.districts.park.rifts)
    expect(outside.player.x).to_be(village.districts.park.start.x)
    outside.start(true, 1, "nowhere")
    expect(outside.district).to_be("street")
    outside.start(false, 1)
    expect(outside.player.x).to_be(village.spawn.x)
  end)

  it("the park's glowing tiles sting, and the river rises", function()
    progress.reset()
    outside.start(true, 1, "park")
    local l = village.districts.park.lava[1]
    local p = outside.player
    p.x, p.z = (l[1] + l[3]) / 2, (l[2] + l[4]) / 2
    expect(outside.on_lava(p.x, p.z)).to_be(true)
    local hp = outside.hp
    outside.update(1 / 60, fake())
    expect(outside.hp).to_be(hp - 1)
    outside.update(1 / 60, fake())
    expect(outside.hp).to_be(hp - 1)          -- a second to hop off
    outside.draw()
    outside.start(true, 1, "river")
    expect(outside.on_lava(p.x, p.z)).to_be(false)
    local w = outside.water
    for _ = 1, 60 do outside.update(1 / 60, fake()) end
    expect(outside.water > w).to_be(true)
  end)

  it("the finale's boss is the Big Glitch", function()
    progress.reset()
    i18n.set("en")
    outside.start(true, 5, "square")
    expect(outside.plan.boss.design.name).to_be("The Big Glitch")
    expect(outside.plan.boss.stats.hp).to_be(30)
    expect(outside.plan.boss.design.sheet ~= nil).to_be(true) -- the look comes from a real boss
    outside.next = #outside.plan.waves + 1
    glitch.reset()
    outside.update(1 / 60, fake())
    expect(outside.boss.design.name).to_be("The Big Glitch")
    outside.draw()
  end)

  it("neighbours talk by day, and say new things as the story goes on", function()
    progress.reset()
    i18n.set("en")
    outside.start(false, 1)
    local mo = village.npcs[1]
    outside.player.x, outside.player.z = mo.x + 1, mo.z
    outside.update(1 / 60, fake({ interact = true }))
    expect(outside.message).to_be("Mo: " .. i18n.t("npc.mo.1"))
    expect(story.state().events["talked:mo"]).to_be(true)
    outside.draw()
    progress.get().day = 6
    expect(outside.npc_line(mo)).to_be(i18n.t("npc.mo.2"))
    story.state().finished = true
    expect(outside.npc_line(mo)).to_be(i18n.t("npc.mo.3"))
    expect(outside.near_npc(0, 0)).to_be(nil)
    outside.draw_npc({ id = "x", x = 1, z = 1, sheet = "missing", cell = 0 })
  end)
end)

describe("nights at home", function()
  local function bed()
    game.mode = "room"
    game.actions.bed()
  end

  it("dispatches every kind of night from the bed", function()
    progress.reset()
    game.start()
    progress.get().day = 2
    bed()
    expect(game.mode).to_be("lightning")
    expect(game.dream).to_be("sample")
    game.draw()
    step(200)
    expect(game.mode).to_be("inside")
    expect(game.after_inside).to_be("sample")
    require("enter.inside").done, require("enter.inside").result = true, "won"
    step()
    expect(game.mode).to_be("sleep")
    expect(story.state().events.won_game).to_be(true)
    expect(story.state().nights["2"]).to_be(true)
    step(200)
    expect(game.mode).to_be("room")
    expect(progress.get().day).to_be(3)
  end)

  it("own and finale nights pull you into your newest game", function()
    progress.reset()
    local c = assert(cart.read("dungeon_dash", "sample"))
    kos.cart, kos.view = nil, "desktop"
    expect(game.dream_cart("own").id).to_be("pixel_garden")  -- nothing published yet
    require("net.night").publish(c)
    expect(game.dream_cart("own").id).to_be("dungeon_dash")
    expect(story.state().events.published).to_be(true)
    progress.get().day = 8
    bed()
    step(200)
    expect(game.after_inside).to_be("finale")
    require("enter.inside").done, require("enter.inside").result = true, "left"
    step()
    expect(game.mode).to_be("room")
    expect(game.storm_pending).to_be("square")
    bed()                                    -- the storm is waiting: no sleeping now
    expect(game.mode).to_be("room")
    game.go_outside()
    expect(outside.district).to_be("square")
    outside.done, outside.result = true, "won"
    step()
    expect(game.storm_pending).to_be(nil)
    expect(story.state().achievements.big_glitch).to_be(true)
    expect(game.mode).to_be("sleep")
    step(200)
    game.mode = "room"
  end)

  it("storm nights wait for you outside in their district", function()
    progress.reset()
    progress.get().day = 6
    bed()
    expect(game.storm_pending).to_be("river")
    game.go_outside()
    expect(outside.district).to_be("river")
    outside.done, outside.result = true, "home"
    step()
    expect(game.storm_pending).to_be("river")
    game.storm_pending = nil
  end)

  it("the festival rolls the credits, then the village is yours", function()
    progress.reset()
    i18n.set("en")
    require("net.night").publish(assert(cart.read("dungeon_dash", "sample")))
    progress.get().day = 9
    bed()
    expect(game.mode).to_be("festival")
    local lines = table.concat(game.festival_lines(), "\n")
    expect(lines:find("Dungeon Dash", 1, true) ~= nil).to_be(true)
    step(10)
    game.draw()
    step(130)
    bs.inject_key("E", true)
    step()
    bs.inject_key("E", false)
    expect(game.mode).to_be("sleep")
    expect(story.finished()).to_be(true)
    step(200)
    expect(progress.get().day).to_be(10)
    bed()
    expect(game.mode).to_be("sleep")          -- the sandbox: just sleep
    step(200)
  end)

  it("shows a note when something is earned", function()
    progress.reset()
    story.event("ran")
    expect(require("hud").message:find("First run", 1, true) ~= nil).to_be(true)
    expect(kos.message:find("First run", 1, true) ~= nil).to_be(true)
  end)
end)

describe("KITE Messages app", function()
  local app = require("kite.apps.messages")
  local cv = bs.texture_new(480, 270)
  local function click(x, y) app.update(0, { x = x, y = y, pressed = true }) end

  it("wraps text into lines", function()
    local lines = app.wrap("aaa bbb ccc ddd", 7)
    expect(#lines).to_be(2)
    expect(lines[1]).to_be("aaa bbb")
    expect(#app.wrap("", 5)).to_be(0)
  end)

  it("shows today, challenges and trophies", function()
    progress.reset()
    kos.init()
    kos.open_app("messages")
    expect(kos.view).to_be("app")
    for _, tab in ipairs({ 4, 100, 196 }) do
      click(tab + 5, 25)
      app.draw(cv)
      app.update(0, { x = 0, y = 0, pressed = false })
    end
    expect(app.tab).to_be("trophies")
    story.state().achievements.first_run = true
    app.draw(cv)
    progress.get().day = 10
    story.state().finished = true
    click(9, 25)
    app.draw(cv)
    click(4 + 94 + 5, 225)                    -- the Storm Machine: the park
    expect(app.storm).to_be("park")
    kos.update(1 / 60, {}, false)
    expect(kos.storm_request).to_be("park")
    kos.storm_request = nil
    click(9, 205)                             -- New Game+
    expect(story.day()).to_be(1)
    app.draw(cv)
  end)

  it("keeps grown-up settings behind a maths question", function()
    progress.reset()
    app.open()
    app.unlocked, app.question = nil, nil
    click(4 + 3 * 96 + 5, 25)
    expect(app.tab).to_be("grownups")
    app.draw(cv)
    local q = app.question
    local right, wrong
    for i, v in ipairs(q.answers) do if v == q.a * q.b then right = i else wrong = wrong or i end end
    click(4 + (wrong - 1) * 60 + 5, 85)
    expect(app.unlocked).to_be(nil)
    q = app.question
    for i, v in ipairs(q.answers) do if v == q.a * q.b then right = i end end
    click(4 + (right - 1) * 60 + 5, 85)
    expect(app.unlocked).to_be(true)
    click(9, 85)
    expect(story.teacher()).to_be(true)
    app.draw(cv)
    click(80 + 5, 105)
    expect(story.day()).to_be(2)
    click(9, 105)
    expect(story.day()).to_be(1)
    click(9, 85)
    expect(story.teacher()).to_be(false)
    app.draw(cv)
  end)
end)

describe("story events from the KITE", function()
  it("notices running, saving, apps and the Python view", function()
    progress.reset()
    kos.init()
    local c = assert(cart.read("garden_blocks", "sample"))
    kos.carts = { { id = "garden_blocks", source = "sample" } }
    kos.view = "carts"
    kos.click(10, 33)
    local ev = story.state().events
    expect(ev["opened:garden_blocks"]).to_be(true)
    kos.run()
    expect(ev["ran_lang:blocks"] and ev["ran:garden_blocks"]).to_be(true)
    kos.view = "blocks"
    for _, b in ipairs({ 1, 2, 3, 4 }) do
      local x = kos.W - 66 * b + 5
      if not ev.python_view then kos.click(x, 5) end
      kos.view = "blocks"
    end
    expect(ev.python_view).to_be(true)
    kos.open_app("level")
    expect(ev["edited:level"]).to_be(true)
    kos.view = "desktop"
    local shop = require("net.shop")
    progress.get().coins = 1000
    expect(shop.buy(shop.items[1])).to_be(true)
    expect(ev.bought).to_be(true)
    expect(c.id).to_be("garden_blocks")
  end)

  it("the KITE boot screen hangs until FRAME is added", function()
    progress.reset()
    kos.init()
    local c = assert(cart.read("kite_boot", "sample"))
    kos.cart = c
    kos.editor = require("kite.editor").new(c.code, "asm")
    kos.run()
    for _ = 1, 260 do kos.update(1 / 60, {}, false) end
    expect(kos.view).to_be("editor")           -- the error took us back to the code
    expect(story.state().events.boot_fixed).to_be(nil)
    kos.editor = require("kite.editor").new(c.code:gsub("idle:   JMP idle", "idle:   FRAME\n        JMP idle"), "asm")
    kos.run()
    for _ = 1, 260 do kos.update(1 / 60, {}, false) end
    expect(kos.view).to_be("run")
    expect(story.state().events.boot_fixed).to_be(true)
  end)
end)

describe("cartridge list", function()
  it("pages when there are more carts than rows", function()
    kos.init()
    kos.view, kos.carts = "carts", cart.list()
    expect(#kos.carts > 15).to_be(true)
    kos.draw()
    kos.click(kos.W - 132 + 5, 5)              -- ">"
    expect(kos.selected).to_be(16)
    kos.draw()
    kos.click(10, 5)                           -- the title bar is not a cart
    expect(kos.view).to_be("carts")
    kos.click(10, 33)
    expect(kos.cart.id).to_be(kos.carts[16].id)
    kos.view = "carts"
    kos.click(kos.W - 198 + 5, 5)              -- "<"
    expect(kos.selected).to_be(1)
  end)
end)
