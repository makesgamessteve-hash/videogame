local base64 = require("lib.base64")
local share = require("kite.share")
local cart = require("kite.cart")
local json = require("lib.json")
local settings = require("settings")
local input = require("input")
local kos = require("kite.os")
local util = require("lib.util")
local i18n = require("i18n")
local progress = require("progress")

describe("base64", function()
  it("round-trips every length and rejects junk", function()
    for _, s in ipairs({ "", "a", "ab", "abc", "abcd", "\0\255\1binary\128" }) do
      expect(base64.decode(base64.encode(s))).to_be(s)
    end
    expect(base64.encode("Man")).to_be("TWFu")
    expect(base64.encode("M")).to_be("TQ==")
    expect(base64.decode("abc")).to_be(nil)          -- wrong length
    expect(base64.decode("ab!d")).to_be(nil)         -- bad character
    expect(base64.decode("a=bc")).to_be(nil)         -- padding in the middle
    expect(base64.decode("TQ==TWFu")).to_be(nil)     -- padding before the end
    expect(base64.decode(42)).to_be(nil)
  end)
end)

-- Remove a cart the test installed, so the player's folder stays as it was.
local function uninstall(id)
  for _, dir in ipairs({ "levels", "voxels" }) do
    for _, f in ipairs(bs.user_list("carts/" .. id .. "/" .. dir)) do bs.user_remove("carts/" .. id .. "/" .. dir .. "/" .. f) end
    bs.user_remove("carts/" .. id .. "/" .. dir)
  end
  for _, f in ipairs(bs.user_list("carts/" .. id)) do bs.user_remove("carts/" .. id .. "/" .. f) end
  bs.user_remove("carts/" .. id)
end

describe("sharing carts", function()
  local function clear_imports()
    for _, f in ipairs(bs.user_list("imports")) do bs.user_remove("imports/" .. f) end
  end

  it("packs a cart with all its files and installs it under a free name", function()
    local c = assert(cart.read("dungeon_dash", "sample"))
    local text = share.pack(c, "print('remix')")
    local pack = assert(share.unpack(text))
    expect(pack.id).to_be("dungeon_dash")
    expect(pack.files["main.py"]).to_be("print('remix')")
    expect(pack.files["sprites.png"]).to_be(c.sprites)
    expect(pack.files["levels/cellar.json"] ~= nil).to_be(true)
    local id = share.install(pack)
    expect(id:match("^dungeon_dash_%d+$") ~= nil).to_be(true) -- the sample keeps its name
    local mine = assert(cart.read(id, "user"))
    expect(mine.code).to_be("print('remix')")
    local again = share.install(pack)
    expect(again ~= id and again:match("^dungeon_dash_%d+$") ~= nil).to_be(true)
    uninstall(id)
    uninstall(again)
    expect(cart.read(id, "user")).to_be(nil)
  end)

  it("exports to the exports folder and imports from imports", function()
    clear_imports()
    local c = assert(cart.read("garden_blocks", "sample"))
    c.id = "my_garden_blocks"
    local path = share.export(c)
    expect(path).to_be("exports/garden_blocks.kitecart")
    bs.user_write("imports/garden.kitecart", bs.user_read(path))
    bs.user_write("imports/notes.txt", "not a cart")
    expect(#share.imports()).to_be(1)
    local id = share.import("garden.kitecart")
    expect(cart.read(id, "user").lang).to_be("blocks")
    uninstall(id)
    expect(#share.imports()).to_be(0)                     -- installed files leave the imports folder
    bs.user_remove("imports/notes.txt")
  end)

  it("refuses broken or dangerous files", function()
    local function pack(t) return json.encode(t) end
    local good = { ["cart.json"] = base64.encode('{"language":"python"}'), ["main.py"] = base64.encode("x = 1") }
    expect(select(2, share.unpack("{"))).to_be("not_a_cart")
    expect(select(2, share.unpack(nil))).to_be("too_big")
    expect(select(2, share.unpack(pack({ kitecart = 2, id = "a", files = good })))).to_be("not_a_cart")
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "Bad Name", files = good })))).to_be("bad_name")
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "a", files = { ["../evil"] = "" } })))).to_be("bad_name")
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "a", files = { ["/abs"] = "" } })))).to_be("bad_name")
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "a", files = { ["x.py"] = "!!!!" } })))).to_be("not_a_cart")
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "a", files = { ["main.py"] = "" } })))).to_be("not_a_cart")
    local many = {}
    for i = 1, share.MAX_FILES + 1 do many["f" .. i] = "" end
    expect(select(2, share.unpack(pack({ kitecart = 1, id = "a", files = many })))).to_be("too_big")
    local ok = share.unpack(pack({ kitecart = 1, id = "a", title = 5, files = good }))
    expect(ok.title).to_be("a")
    clear_imports()
    bs.user_write("imports/bad.kitecart", "nope")
    expect(select(2, share.import("bad.kitecart"))).to_be("not_a_cart")
    expect(#share.imports()).to_be(1)                     -- kept, so the player can see it failed
    clear_imports()
  end)

  it("works from the KITE-Net app", function()
    clear_imports()
    local app = require("kite.apps.net")
    local cv = bs.texture_new(480, 270)
    local c = assert(cart.read("pixel_garden", "sample"))
    app.open(c)
    app.update(0, { x = 4 + 3 * 100 + 5, y = 25, pressed = true })
    expect(app.tab).to_be("share")
    app.draw(cv)
    app.update(0, { x = 10, y = 50, pressed = true })     -- export
    expect(app.notice:find("exports/pixel_garden.kitecart", 1, true) ~= nil).to_be(true)
    bs.user_write("imports/garden.kitecart", bs.user_read("exports/pixel_garden.kitecart"))
    bs.user_write("imports/junk.kitecart", "{}")
    app.draw(cv)
    app.update(0, { x = 20, y = 122, pressed = true })    -- first file: garden
    expect(app.notice:find("pixel_garden", 1, true) ~= nil).to_be(true)
    uninstall(app.notice:match("(pixel_garden[%w_]*)"))
    app.update(0, { x = 20, y = 122, pressed = true })    -- now junk
    expect(app.notice).to_be(i18n.t("net.import_not_a_cart"))
    app.update(0, { x = 20, y = 260, pressed = true })    -- nothing there
    app.open(nil)
    app.draw(cv)
    app.tab = "publish"
    clear_imports()
  end)
end)

describe("settings", function()
  it("keeps values, steps through choices and survives broken saves", function()
    bs.save_write("settings", "not json")
    settings.load()
    expect(settings.get("quality")).to_be("high")
    settings.values.look = "fast"                         -- unknown value: default
    expect(settings.get("look")).to_be(1)
    settings.cycle("look")
    expect(settings.get("look")).to_be(1.5)
    settings.load()
    expect(settings.get("look")).to_be(1.5)               -- saved
    settings.cycle("quality")
    expect(settings.get("quality")).to_be("low")
    settings.set("quality", "high")
    settings.set("calm_flashes", true)
    expect(settings.flash()).to_be(0.25)
    settings.set("calm_flashes", false)
    expect(settings.flash()).to_be(1)
    settings.set("look", 1)
  end)

  it("change look speed, inversion and VR snap turning", function()
    local real_xr, real_axis = bs.xr_active, bs.pad_axis
    local axis = 0
    bs.pad_axis = function(name) return name == "rightx" and axis or 0 end
    input.end_step()
    input.virtual.look_x, input.virtual.look_y = 10, 10
    local x, y = input.look(1 / 60)
    settings.set("invert", true)
    settings.set("look", 2)
    input.virtual.look_x, input.virtual.look_y = 10, 10
    local x2, y2 = input.look(1 / 60)
    expect(x2).to_be_near(x * 2, 1e-9)
    expect(y2).to_be_near(-y * 2, 1e-9)
    settings.set("invert", false)
    settings.set("look", 1)
    input.end_step()
    bs.xr_active = function() return true end
    axis = 0.9
    expect(input.look(1 / 60)).to_be_near(math.pi / 6, 1e-9) -- one step...
    expect(input.look(1 / 60)).to_be(0)                     -- ...until the stick comes back
    axis = 0
    input.look(1 / 60)
    axis = -0.9
    expect(input.look(1 / 60)).to_be_near(-math.pi / 6, 1e-9)
    settings.set("snap_turn", false)
    axis = 0.5
    expect(input.look(1 / 60) > 0).to_be(true)             -- smooth turning
    settings.set("snap_turn", true)
    bs.xr_active, bs.pad_axis = real_xr, real_axis
  end)

  it("has an app with one row per option", function()
    local app = require("kite.apps.settings")
    local cv = bs.texture_new(480, 270)
    kos.init()
    kos.open_app("settings")
    expect(kos.view).to_be("app")
    app.draw(cv)
    local rows = app.rows()
    expect(#rows).to_be(#settings.OPTIONS)
    local function click(id)
      for _, r in ipairs(rows) do if r.option.id == id then app.update(0, { x = r.x + 2, y = r.y + 2, pressed = true }) end end
    end
    click("relaxed")
    expect(settings.get("relaxed")).to_be(true)
    click("relaxed")
    click("language")
    expect(settings.get("language")).to_be("en")
    click("language")
    expect(i18n.lang()).to_be("de")
    app.draw(cv)
    click("language")
    expect(settings.get("language")).to_be("auto")
    i18n.set("en")
    app.update(0, { x = 1, y = 1, pressed = true })
    app.update(0, { x = 1, y = 1, pressed = false })
  end)

  it("relaxed storms give more hearts and slower glitchlings", function()
    local outside = require("storm.outside")
    progress.reset()
    outside.start(true, 1, "street")
    local hp = outside.max_hp
    settings.set("relaxed", true)
    outside.start(true, 1, "street")
    expect(outside.max_hp).to_be(hp + 3)
    outside.spawn_timer = 0
    outside.update(1 / 60, { look = function() return 0, 0 end, move = function() return 0, 0 end, pressed = function() return false end })
    local g = require("storm.glitchlings").list[1]
    expect(g.speed).to_be_near(outside.plan.waves[1].stats.speed * 0.7, 1e-9)
    settings.set("relaxed", false)
  end)
end)

describe("gamepad cursor on the KITE", function()
  it("moves with the pad, clicks with A and goes back with B", function()
    local real = bs.last_device
    bs.last_device = function() return "gamepad" end
    kos.init()
    local pad = { false, true, false, true, false, false }
    for _ = 1, 10 do kos.update(1 / 60, pad, false) end
    expect(kos.pad_cursor.x).to_be(kos.W // 2 + 30)
    expect(kos.touch).to_be(true)                         -- the on-screen keyboard shows up
    kos.draw()
    kos.pad_cursor.x, kos.pad_cursor.y = 14 + 5, 80 + 5   -- the Carts icon
    kos.update(1 / 60, { false, false, false, false, true, false }, false)
    expect(kos.view).to_be("carts")
    kos.update(1 / 60, { false, false, false, false, false, true }, false)
    expect(kos.view).to_be("desktop")
    bs.last_device = real
    kos.update(1 / 60, {}, false)
    expect(kos.pad_cursor).to_be(nil)
  end)
end)

describe("text wrapping", function()
  it("wraps long messages on the HUD", function()
    local lines = util.wrap(string.rep("word ", 30), 58)
    expect(#lines).to_be(3)
    for _, l in ipairs(lines) do expect(#l <= 58).to_be(true) end
    local hud = require("hud")
    hud.show(string.rep("long text ", 12))
    hud.draw(nil, nil)
  end)
end)
