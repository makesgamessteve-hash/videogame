local cart = require("kite.cart")
local ui = require("kite.ui")
local seq = require("audio.sequencer")

local function fresh()
  local c = assert(cart.read("dungeon_dash", "sample"))
  c.sheet = nil
  return c
end

local function ptr(x, y, down, pressed) return { x = x, y = y, down = down, pressed = pressed } end
local function tap(app, x, y) app.update(1 / 60, ptr(x, y, true, true)) end
local cv = bs.texture_new(480, 270)

describe("sequencer", function()
  it("plays notes on their steps and loops", function()
    bs.sound_stop_all()
    local song = { bpm = 120, steps = 4, tracks = { { instrument = "x", notes = { { 0, 60, 1 }, { 2, 64, 2 } } } } }
    local p = seq.new(song, { x = { wave = "sine", vol = 0.1 } })
    seq.update(p, 0.01)
    expect(bs.sound_active()).to_be(1)
    seq.update(p, 1.0)                          -- 8 steps later: looped twice
    expect(p.step).to_be(8)
    seq.stop(p)
    seq.update(p, 1.0)
    expect(p.step).to_be(8)
    expect(seq.freq(69)).to_be(440)
    seq.note(nil, 60, 0.1)
    local d = seq.new({ tracks = {} })
    seq.update(d, 0.5)
  end)

  it("keeps steps frame-exact at 60 frames a second", function()
    -- at 150 bpm a step is 6 frames: step s must start on tick 6 * s, even after minutes
    local p = seq.new({ bpm = 150, steps = 4096, tracks = {} })
    local late = 0
    for n = 1, 60 * 120 do
      seq.update(p, 1 / 60)
      if n % 6 == 0 and p.step ~= n // 6 then late = late + 1 end
    end
    expect(late).to_be(0)
  end)
end)

describe("ui", function()
  it("draws widgets and maps sliders", function()
    local r = ui.slider(cv, 0, 0, 200, "x", 5, 0, 10)
    expect(ui.slider_value(r, r.x + r.w, 0, 10)).to_be(10)
    expect(ui.slider_value(r, -100, 0, 10)).to_be(0)
    local rows = ui.list(cv, 0, 0, 100, { "a", "b" }, 2)
    expect(ui.hit(rows, 5, 13).index).to_be(2)
    expect(ui.hit(rows, 500, 500)).to_be(nil)
    ui.button(cv, { x = 0, y = 0, w = 40, h = 10, label = "ok" }, true)
    expect(#ui.sorted_keys({ b = 1, a = 2 })).to_be(2)
    expect(#ui.sorted_keys(nil)).to_be(0)
  end)
end)

describe("sprite editor", function()
  it("paints, fills, picks, erases, flips and clears", function()
    local app = require("kite.apps.sprites")
    local c = fresh()
    app.cell = nil
    app.open(c)
    app.cell = 6                                  -- an empty cell
    app.color = 8
    app.tool = "pen"
    app.paint(0, 0)
    expect(bs.texture_get(c.sheet, 6 * 16, 0)).to_be(ui.color(8))
    app.tool = "fill"; app.color = 12; app.paint(5, 5)
    expect(bs.texture_get(c.sheet, 6 * 16 + 15, 15)).to_be(ui.color(12))
    app.paint(5, 5)                               -- same colour: nothing to do
    app.tool = "pick"; app.color = 0; app.paint(0, 0)
    expect(app.color).to_be(8)
    app.tool = "erase"; app.paint(0, 0)
    expect(bs.texture_get(c.sheet, 6 * 16, 0)).to_be(0)
    app.flip()
    app.clear()
    tap(app, 200 + 2 * 32 + 1, 24 + 1 * 32 + 1)    -- pick sheet cell 10
    expect(app.cell).to_be(10)
    tap(app, 8 + 3 * 12 + 1, 161)                 -- palette colour 3
    expect(app.color).to_be(3)
    tap(app, 145, 25)                             -- tool: pen
    tap(app, 145, 24 + 4 * 18 + 1)                -- flip
    app.update(1 / 60, ptr(20, 30, true, false))  -- drag paint
    app.update(1 / 60, ptr(0, 0, false, false))
    app.draw(cv)
    app.sync(c)
    expect(#c.sprites > 0).to_be(true)
    app.sync({})
    local blank = { info = {} }
    app.sheet = nil
    app.open(blank)
    expect(bs.texture_size(blank.sheet)).to_be(128)
    tap(app, 200 + 31, 24 + 127)                  -- a cell beyond a 4-row sheet stays valid
  end)
end)

describe("animator", function()
  it("creates and edits animations", function()
    local app = require("kite.apps.anim")
    local c = fresh()
    c.info.anims = nil
    app.selected = nil
    app.open(c)
    local b = { new = 130, add = 194, remove = 258 }
    tap(app, b.new + 1, 181)
    expect(c.info.anims.anim1 ~= nil).to_be(true)
    tap(app, b.add + 1, 181)
    expect(#c.info.anims.anim1.frames).to_be(2)
    tap(app, b.remove + 1, 181)
    tap(app, b.remove + 1, 181)                   -- keeps at least one frame
    expect(#c.info.anims.anim1.frames).to_be(1)
    tap(app, 131, 199)                            -- slower
    tap(app, 195, 199)                            -- faster
    tap(app, b.new + 1, 181)
    tap(app, 10, 25)                              -- select first in list
    tap(app, 10, 200)                             -- empty row
    app.update(1 / 60, ptr(0, 0, false, false))
    app.draw(cv)
    tap(app, 259, 199)                            -- delete
    tap(app, 259, 199)
    tap(app, 259, 199)
    tap(app, 195, 181); tap(app, 131, 199); tap(app, 195, 199); tap(app, 259, 181) -- no anim selected
    app.draw(cv)
  end)
end)

describe("level editor", function()
  it("paints, scrolls and adds levels", function()
    local app = require("kite.apps.level")
    local c = fresh()
    app.level = nil
    app.open(c)
    app.brush = "#"
    app.paint(1, 1)
    expect(c.levels.cellar.rows[2]:sub(2, 2)).to_be("#")
    app.paint(-1, 0)
    app.paint(999, 999)
    app.update(1 / 60, ptr(4 + 16 * 3 + 1, 22 + 16 * 2 + 1, true, false))
    tap(app, 365, 25)                             -- first palette char
    for _, k in ipairs({ "Right", "Left", "Down", "Up" }) do
      bs.inject_key(k, true); app.update(1 / 60, ptr(0, 0, false, false)); bs.inject_key(k, false); bs.input_end_step()
    end
    tap(app, 365, 211)                            -- new level
    expect(#c.info.levels).to_be(3)
    tap(app, 365, 193)                            -- previous level
    tap(app, 423, 193)                            -- next level
    tap(app, 423, 211)                            -- 3D peek
    expect(app.message).to_be("peek")
    app.draw(cv)
    app.update(1 / 60, ptr(0, 0, false, false))
    local empty = { info = {}, levels = {} }
    app.level = 1
    app.open(empty)
    app.paint(0, 0)
    app.draw(cv)
  end)
end)

describe("sound editor", function()
  it("edits effects and instruments", function()
    local app = require("kite.apps.sound")
    local c = fresh()
    app.selected, app.tab = nil, "sounds"
    app.open(c)
    tap(app, 10, 41)                              -- select + play first sound
    local s = c.info.sounds[ui.sorted_keys(c.info.sounds)[1]]
    app.update(1 / 60, ptr(300, 41, true, false)) -- drag the freq slider
    expect(s.freq > 40).to_be(true)
    for _, x in ipairs({ 141, 205, 269, 333 }) do tap(app, x, 231) end -- play new mutate wave
    local cur = c.info.sounds[ui.sorted_keys(c.info.sounds)[app.selected]]
    cur.wave = "kazoo"
    tap(app, 333, 231)
    expect(cur.wave).to_be("square")
    tap(app, 397, 231)                            -- delete
    tap(app, 63, 23)                              -- instruments tab
    expect(app.tab).to_be("instruments")
    tap(app, 205, 231)                            -- new instrument
    tap(app, 10, 41)
    bs.inject_key("Z", true)
    app.update(1 / 60, ptr(0, 0, false, false))
    bs.inject_key("Z", false)
    bs.input_end_step()
    app.draw(cv)
    tap(app, 5, 23)
    app.draw(cv)
    local empty = { info = {} }
    app.open(empty)
    app.selected = 5
    app.play()
    tap(app, 269, 231); tap(app, 333, 231)        -- mutate / wave with nothing selected
    app.update(1 / 60, ptr(300, 41, true, false))
  end)
end)

describe("music editor", function()
  it("edits songs and plays them", function()
    local app = require("kite.apps.music")
    local c = fresh()
    app.selected = nil
    app.open(c)
    local labels = { "new", "next", "play", "track", "inst", "bpm-", "bpm+", "<", ">" }
    local function btn(name) for i, l in ipairs(labels) do if l == name then tap(app, 4 + (i - 1) * 47 + 1, 23) end end end
    app.selected = 1
    tap(app, 37, 41)                              -- add a note
    tap(app, 37, 41)                              -- and remove it again
    btn("play")
    app.update(0.5, ptr(0, 0, false, false))
    app.draw(cv)
    btn("play")
    btn("track"); btn("inst"); btn("inst"); btn("bpm-"); btn("bpm+"); btn(">"); btn("<"); btn("next")
    tap(app, 37, 41)                              -- note on a new track
    bs.inject_key("Up", true); app.update(1 / 60, ptr(0, 0, false, false)); bs.inject_key("Up", false); bs.input_end_step()
    bs.inject_key("Down", true); app.update(1 / 60, ptr(0, 0, false, false)); bs.inject_key("Down", false); bs.input_end_step()
    btn("new")
    btn("inst")
    c.info.instruments = {}
    btn("inst")
    app.draw(cv)
    local empty = { info = {} }
    app.open(empty)
    app.toggle(0, 60)
    btn("bpm-"); btn("bpm+"); btn("play"); btn("inst"); btn(">")
    app.draw(cv)
  end)
end)

describe("library", function()
  it("copies assets into the cart", function()
    local app = require("kite.apps.library")
    local sprites = require("kite.apps.sprites")
    local c = fresh()
    c.info.sounds, c.info.songs, c.info.instruments, c.info.voxels = nil, nil, nil, nil
    app.open(c)
    sprites.cell = 31
    tap(app, 5, 41)                               -- copy sprite 0 to cell 31, cursor wraps to 0
    expect(sprites.cell).to_be(0)
    tap(app, 49, 231)                             -- next theme
    tap(app, 5, 231)                              -- previous theme
    app.draw(cv)
    for i, tab in ipairs({ "sounds", "instruments", "songs", "voxels" }) do
      tap(app, 4 + i * 92 + 1, 23)
      expect(app.tab).to_be(tab)
      tap(app, 5, 41)                             -- select first
      tap(app, 301, 231)                          -- play
      app.update(0.2, ptr(0, 0, false, false))
      tap(app, 365, 231)                          -- add
      app.draw(cv)
    end
    expect(next(c.info.sounds) ~= nil).to_be(true)
    expect(next(c.info.songs) ~= nil).to_be(true)
    expect(#c.info.voxels).to_be(1)
    app.selected = 999
    app.add()
    app.update(1 / 60, ptr(5, 300, false, true)) -- outside the list
  end)
end)
