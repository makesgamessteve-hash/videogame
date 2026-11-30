local game = require("main")
local hud = require("hud")
local i18n = require("i18n")

local function step(n)
  for _ = 1, n or 1 do
    game.update(1 / 60)
    bs.input_end_step()
  end
end

describe("main game", function()
  it("starts in the bedroom", function()
    game.start()
    expect(game.player.z).to_be(game.room.spawn.z)
    game.draw()
    local n = 0
    for _ in pairs(game.room.parts) do n = n + 1 end
    expect(bs.draw_count() >= n).to_be(true)
  end)

  it("captures and releases the mouse", function()
    bs.inject_mouse_button(1, true)
    step()
    expect(game.captured).to_be(true)
    bs.inject_mouse_button(1, false)
    bs.inject_key("Escape", true)
    step()
    expect(game.captured).to_be(false)
    bs.inject_key("Escape", false)
    step()
  end)

  it("switches language", function()
    i18n.set("en")
    bs.inject_key("F2", true)
    step()
    bs.inject_key("F2", false)
    expect(i18n.lang()).to_be("de")
    expect(hud.message).to_be(i18n.t("msg.language"))
    i18n.set("en")
  end)

  it("sleeps in the bed and reads the books", function()
    game.start()
    require("progress").reset()
    require("story").after_lightning()
    game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.6, 2.5, math.pi / 2, 0.7
    step()
    expect(game.target and game.target.id).to_be("bed")
    bs.inject_key("E", true)
    step()
    bs.inject_key("E", false)
    expect(game.mode).to_be("sleep")
    step(200)
    expect(game.mode).to_be("room")
    expect(game.clock).to_be(8)
    game.player.x, game.player.z, game.player.yaw, game.player.pitch = 0.9, 1.2, -math.pi / 2, 0
    step()
    expect(game.target and game.target.id).to_be("books")
    bs.inject_key("E", true)
    step()
    bs.inject_key("E", false)
    expect(game.mode).to_be("book")
    game.draw()
    local reader = require("books.reader")
    reader.try = { text = "print(1)", lang = "python" }
    step()
    expect(game.mode).to_be("computer")
    game.mode = "book"
    reader.try, reader.closed = nil, true
    step()
    expect(game.mode).to_be("room")
    game.mode = "sleep"
    game.sleep_time = 0
    require("net.night").start()
    game.draw()
    game.mode = "room"
  end)

  it("advances the clock and keeps the candle burning", function()
    local before = game.clock
    bs.inject_key("F3", true)
    step()
    bs.inject_key("F3", false)
    expect(game.clock).to_be((before + 3) % 24)
    step(60)
    expect(bs.particle_count() > 0).to_be(true)
  end)

  it("hides the mouse hint for gamepad and touch players and lets messages expire", function()
    bs.inject_pad_button("a", true)
    step()
    bs.inject_pad_button("a", false)
    game.draw()
    bs.inject_touch(9, 10, 10, true)
    step()
    expect(require("touch").active).to_be(true)
    game.draw()
    bs.inject_touch(9, 10, 10, false)
    step(300)
    expect(hud.message).to_be(nil)
  end)
end)
