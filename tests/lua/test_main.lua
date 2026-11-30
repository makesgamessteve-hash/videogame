describe("main.lua", function()
  local game = require("main")

  it("returns update and draw", function()
    expect(type(game.update)).to_be("function")
    expect(type(game.draw)).to_be("function")
  end)

  it("spins the cube with simulated time", function()
    local before = game.angle()
    for _ = 1, 60 do game.update(1 / 60) end
    expect(game.angle() - before).to_be_near(0.8, 1e-9)
  end)

  it("queues exactly one cube per frame", function()
    game.draw()
    expect(bs.draw_count()).to_be(1)
  end)
end)
