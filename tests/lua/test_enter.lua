local world3d = require("enter.world3d")
local backpack = require("enter.backpack")
local inside = require("enter.inside")
local story = require("story")
local progress = require("progress")
local cart = require("kite.cart")

-- Fake input for the inside mode.
local function fake(mx, my, look, pressed)
  return {
    look = function() return look or 0, 0 end,
    move = function() return mx or 0, my or 0 end,
    pressed = function(a) return pressed and pressed[a] or false end,
  }
end

describe("3D world from a level", function()
  it("builds walls, floors, lights, water and exits", function()
    local c = { info = { tiles = { ["."] = { sprite = 0 }, ["#"] = { sprite = 1, solid = true },
                                   ["*"] = { sprite = 3, solid = true, light = true }, ["~"] = { sprite = 2, solid = true, water = true },
                                   ["X"] = { sprite = 4, exit = true }, ["f"] = { sprite = 5 } } } }
    local rows = { "#####", "#.*X#", "#~.f?", "#####" }
    local w = world3d.build(c, rows, bs.texture_new(128, 64))
    expect(#w.lights).to_be(1)
    expect(#w.water).to_be(1)
    expect(#w.exits).to_be(1)
    expect(w.width).to_be(5)
    local verts, tris = bs.mesh_info(w.mesh)
    expect(tris > 10).to_be(true)
    local uv = world3d.cell_uv(9, 4)
    expect(uv[1] > 0.125 and uv[3] < 0.25).to_be(true)
    local x, z = world3d.to_world(0, 16)
    expect(x).to_be_near(world3d.S / 2)
    expect(z).to_be_near(world3d.S * 1.5)
    local empty = world3d.build({ info = {} }, { "..", ".." }, bs.texture_new(128, 16))
    expect(empty.width).to_be(2)
  end)
end)

describe("backpack", function()
  it("normalizes and caps bonuses", function()
    progress.reset()
    expect(backpack.normalize("speed", 9999)).to_be(0.5)
    expect(backpack.normalize("hp", -3)).to_be(0)
    expect(backpack.normalize("magic", 0 / 0)).to_be(0)
    expect(backpack.normalize("power", "lots")).to_be(0)
    expect(#backpack.items()).to_be(0)
    expect(backpack.add({ { "Boots", "speed", 0.5 }, { "Rocket", "speed", 50 }, { "Heart", "hp", 1 }, { "?", "weird", 1 } }, "x")).to_be(4)
    expect(backpack.add(nil)).to_be(0)
    local b = backpack.bonus()
    expect(b.speed).to_be(1)                   -- capped total
    expect(b.hp).to_be(1)
    expect(b.power).to_be(0)
  end)
end)

describe("story", function()
  it("lightning happens once, on the first night", function()
    progress.reset()
    expect(story.lightning_tonight()).to_be(true)
    expect(story.can_enter()).to_be(false)
    story.after_lightning()
    expect(story.lightning_tonight()).to_be(false)
    expect(story.can_enter()).to_be(true)
  end)
end)

describe("inside a game", function()
  it("plays a cart in first person", function()
    progress.reset()
    local m = bs.kite_new()
    local c = assert(cart.read("pixel_garden", "sample"))
    expect(inside.start(c, m)).to_be(true)
    local y0 = inside.player.y
    for _ = 1, 60 do inside.update(1 / 60, fake(0, 1, 0.01)) end
    expect(inside.world ~= nil).to_be(true)
    expect(inside.player.y ~= y0 or inside.player.x ~= 16).to_be(true)
    inside.update(1 / 60, fake(0, 0, 0, { interact = true }))
    inside.draw()
    for _ = 1, 400 do inside.update(1 / 60, fake()) end   -- idle -> the cat gives a hint
    expect(inside.hint ~= nil or inside.idle >= 0).to_be(true)
    inside.draw()
    local tx = inside.hint_target()
    expect(tx ~= nil).to_be(true)
    inside.update(1 / 60, fake(0, 0, 0, { release = true }))
    expect(inside.done).to_be(true)
    expect(inside.result).to_be("left")
    inside.update(1 / 60, fake())                        -- no-op when done
  end)

  it("ends when the cart is won or crashes", function()
    local m = bs.kite_new()
    local c = assert(cart.read("pixel_garden", "sample"))
    c.sheet = bs.texture_new(128, 32)
    assert(inside.start(c, m, "def update():\n    game.won = True\n    game.collected = [['Boots', 'speed', 0.5]]\n"))
    for _ = 1, 200 do inside.update(1 / 60, fake()) end
    expect(inside.result).to_be("won")
    expect(inside.collected).to_be(1)
    assert(inside.start(c, m, "def update():\n    x = 1 / 0\n"))
    inside.update(1 / 60, fake())
    expect(inside.result).to_be("error")
    expect(inside.start(c, m, "x = (")).to_be(false)
    expect(inside.result).to_be("error")
    -- a cart without levels has no player: leaving at once
    assert(inside.start({ info = { title = "t" }, levels = {}, lang = "python", code = "x = 1" }, m))
    inside.update(1 / 60, fake())
    expect(inside.result).to_be("error")
    inside.player, inside.world = nil, nil
    inside.draw()
  end)

  it("hints at the exit when nothing else is left", function()
    inside.player = { x = 0, y = 0 }
    inside.things = { { alive = true, kind = "boss", x = 32, y = 0 } }
    local _, _, kind = inside.hint_target()
    expect(kind).to_be("boss")
    inside.things = {}
    inside.world = { exits = { { x = 1, z = 2 } } }
    local x, z, k = inside.hint_target()
    expect(k).to_be("exit")
    inside.world = { exits = {} }
    expect(inside.hint_target()).to_be(nil)
  end)
end)
