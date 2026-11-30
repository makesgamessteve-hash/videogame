local touch = require("touch")
local input = require("input")

describe("touch controls", function()
  it("stay off for keyboard players", function()
    bs.inject_key("W", true)
    touch.update(input)
    expect(touch.active).to_be(false)
    bs.inject_key("W", false)
    local before = bs.quad_count()
    touch.draw()
    expect(bs.quad_count()).to_be(before)
  end)

  it("move with the left stick and look with the right half", function()
    bs.inject_touch(1, 100, 200, true)   -- stick start
    bs.inject_touch(2, 300, 100, true)   -- look start
    touch.update(input)
    expect(touch.active).to_be(true)
    input.end_step()
    bs.input_end_step()
    bs.inject_touch(1, 140, 160, true)   -- push up-right
    bs.inject_touch(2, 310, 105, true)   -- drag look
    touch.update(input)
    expect(input.virtual.move_x).to_be(1)
    expect(input.virtual.move_y).to_be(1)
    expect(input.virtual.look_x).to_be(10)
    expect(input.virtual.look_y).to_be(5)
    touch.draw()
    expect(bs.quad_count() > 0).to_be(true)
    input.end_step()
    bs.input_end_step()
    bs.inject_touch(1, 140, 160, false)
    bs.inject_touch(2, 310, 105, false)
    touch.update(input)
    expect(touch.stick).to_be(nil)
    expect(touch.look).to_be(nil)
  end)

  it("presses on-screen buttons", function()
    local b = touch.buttons[1]
    bs.inject_touch(3, b.x + 5, b.y + 5, true)
    touch.update(input)
    expect(input.virtual.pressed[b.action]).to_be(true)
    expect(input.virtual.down[b.action]).to_be(true)
    input.end_step()
    bs.input_end_step()
    bs.inject_touch(3, b.x + 5, b.y + 5, false)
    touch.update(input)
    expect(input.virtual.down[b.action]).to_be(nil)
    touch.draw()
  end)

  it("names the use button after what it does in this mode", function()
    local seen, text = {}, bs.text
    bs.text = function(t, ...) seen[t] = true; return text(t, ...) end
    touch.active = true
    touch.draw("touch.wand")
    bs.text = text
    expect(seen["Wand"] or seen["Stab"]).to_be(true)
  end)
end)
