local player = require("player")
local bedroom = require("world.bedroom")

-- Fake input so the controller can be tested in isolation.
local function fake(mx, my, jump)
  return {
    look = function() return 0, 0 end,
    move = function() return mx or 0, my or 0 end,
    pressed = function(a) return a == "jump" and jump end,
  }
end

local function run(p, inp, seconds)
  for _ = 1, math.floor(seconds * 60) do p:update(1 / 60, inp, bedroom.colliders()) end
end

describe("player", function()
  it("lands on the floor", function()
    local p = player.new(2, 0.5, 2.6, 0)
    run(p, fake(), 1)
    expect(p.y).to_be(0)
    expect(p.on_ground).to_be(true)
  end)

  it("is stopped by the desk and walls", function()
    local p = player.new(2, 0, 2.6, 0)
    run(p, fake(0, 1), 3)
    expect(p.z > 0.7 and p.z < 1.0).to_be(true)  -- desk front is at z = 0.7
    local q = player.new(2, 0, 2.6, math.pi / 2)  -- face east (+x)
    run(q, fake(0, 1), 3)
    expect(q.x < 4.0).to_be(true)
    local w = player.new(2, 0, 2.6, -math.pi / 2) -- face west (-x)
    run(w, fake(0, 1), 3)
    expect(w.x > 0.2).to_be(true)                -- west wall
    local back = player.new(2, 0, 2.6, 0)
    run(back, fake(0, -1), 3)
    expect(back.z < 3.5).to_be(true)
  end)

  it("jumps and hits the ceiling", function()
    local p = player.new(2, 0, 2.6, 0)
    run(p, fake(), 0.2)
    p.y, p.vy = 1.2, 40
    p:update(1 / 60, fake(), bedroom.colliders())
    expect(p.vy).to_be(0)                         -- bumped its head
    local q = player.new(2, 0, 2.6, 0)
    run(q, fake(), 0.2)
    q:update(1 / 60, fake(0, 0, true), bedroom.colliders())
    expect(q.y > 0).to_be(true)
  end)

  it("is deterministic", function()
    local function sim()
      local p = player.new(2, 0, 2.6, 0)
      local inp = { look = function() return 0.01, -0.002 end,
                    move = function() return 0.3, 0.8 end,
                    pressed = function() return p.on_ground end }
      run(p, inp, 4)
      return string.format("%.9f %.9f %.9f %.9f", p.x, p.y, p.z, p.yaw)
    end
    expect(sim()).to_be(sim())
  end)

  it("finds what it looks at", function()
    local p = player.new(2, 0, 1.0, 0)
    local boxes = bedroom.colliders()
    for _, b in ipairs(bedroom.interactive) do table.insert(boxes, 1, b) end
    local t, dist = p:look_target(boxes, 1.6)
    expect(t.id).to_be("kite")
    expect(dist < 1.6).to_be(true)
    p.yaw = math.pi                                -- facing the back wall
    expect(p:look_target(boxes, 1.6)).to_be(nil)
    local ex, ey = p:eye()
    expect(ex).to_be(2)
    expect(ey > 1).to_be(true)
  end)
end)
