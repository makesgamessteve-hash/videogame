local cart = require("kite.cart")
local voxfile = require("kite.voxfile")
local seq = require("audio.sequencer")

local function fresh(id)
  local c = assert(cart.read(id or "dungeon_dash", "sample"))
  c.sheet = nil
  return c
end
local function ptr(x, y, down, pressed) return { x = x, y = y, down = down, pressed = pressed } end
local function tap(app, x, y) app.update(1 / 60, ptr(x, y, true, true)) app.update(1 / 60, ptr(x, y, false, false)) end
local function hold(app, x, y) app.update(1 / 60, ptr(x, y, true, false)) end
local function key(name, fn) bs.inject_key(name, true); fn(); bs.inject_key(name, false); bs.input_end_step() end
local cv = bs.texture_new(480, 270)

describe("voxel files", function()
  it("round-trip models and read library models", function()
    local m = voxfile.new(8)
    m.frames[1][1 + 8 * (2 + 8 * 3)] = 12
    m.frames[2] = { [0] = 8 }
    local back = assert(voxfile.parse(voxfile.encode(m)))
    expect(back.size).to_be(8)
    expect(back.frames[1][1 + 8 * (2 + 8 * 3)]).to_be(12)
    expect(back.frames[2][0]).to_be(8)
    expect(bs.vox_parse(voxfile.encode(m)) ~= nil).to_be(true)
    local lib = assert(voxfile.parse(bs.read("library/voxels/tree.vox")))   -- its own palette: nearest colours
    expect(lib.size).to_be(16)
    expect(next(lib.frames[1]) ~= nil).to_be(true)
    local anim = assert(voxfile.parse(bs.read("library/voxels/forest_blob.vox")))
    expect(#anim.frames).to_be(2)
    expect(select(2, voxfile.parse("nope"))).to_be("not a .vox file")
    expect(select(2, voxfile.parse("VOX \150\0\0\0XXXX\0\0\0\0\0\0\0\0"))).to_be("no MAIN chunk")
    expect(select(2, voxfile.parse("VOX \150\0\0\0MAIN\0\0\0\0\0\0\0\0"))).to_be("no model in the file")
    expect(select(2, voxfile.parse("VOX \150\0\0\0MAIN\0\0\0\0\24\0\0\0SIZE\12\0\0\0\0\0\0\0" .. string.pack("<I4I4I4", 40, 40, 40))))
      .to_be("models can be at most 32 voxels")
    expect(select(2, voxfile.parse("VOX \150\0\0\0MAIN\0\0\0\0\40\0\0\0SI"))).to_be("broken chunk")
    local _, err = bs.vox_parse("junk")
    expect(err ~= nil).to_be(true)
  end)
end)

describe("voxel editor", function()
  it("paints, fills, mirrors, animates, resizes, extrudes and saves", function()
    local app = require("kite.apps.voxel")
    local c = fresh()
    c.info.voxels = nil
    app.open(c)
    expect(#c.info.voxels).to_be(1)                      -- a first model is made
    local s = 192 // 16
    tap(app, 4 + s * 3 + 2, 24 + s * 4 + 2)                -- paint one voxel
    local k0 = 3 + 16 * 4
    expect(app.model.frames[1][k0]).to_be(8)
    app.mirror = true
    hold(app, 4 + s * 1 + 2, 24 + 2)
    expect(app.model.frames[1][16 - 1 - 1]).to_be(8)        -- mirrored copy
    app.mirror = false
    tap(app, 382 + 2, 24 + 2)                              -- palette: colour 0
    expect(app.color).to_be(0)
    app.tool = "fill"
    tap(app, 4 + s * 10 + 2, 24 + s * 10 + 2)              -- fill the empty layer
    expect(app.model.frames[1][10 + 16 * 10]).to_be(0)
    app.fill(10, 10, 0)                                    -- same colour: nothing to do
    app.tool = "erase"
    hold(app, 4 + s * 3 + 2, 24 + s * 4 + 2)
    expect(app.model.frames[1][k0]).to_be(nil)
    key("PageUp", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    expect(app.layer).to_be(1)
    key("PageDown", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    -- every button
    local positions = {
      { 382, 108 }, { 430, 108 }, { 382, 122 }, { 430, 122 }, { 382, 140 }, { 406, 140 }, { 430, 140 },
      { 382, 158 }, { 406, 158 }, { 430, 158 }, { 454, 158 }, { 382, 174 }, { 430, 174 }, { 382, 190 }, { 406, 190 },
      { 430, 190 }, { 382, 206 } }
    for _, p in ipairs(positions) do tap(app, p[1] + 2, p[2] + 2); app.draw(cv) end
    expect(#c.info.voxels).to_be(2)                        -- "new" made a second model
    app.playing = true
    for _ = 1, 20 do app.update(0.05, ptr(0, 0, false, false)) end
    app.playing = false
    for _ = 1, 4 do app.resize() end                       -- 8 -> 32 -> back around
    app.model.size = 8
    app.extrude()                                          -- back to 16 and pressed from the sprite
    expect(app.model.size).to_be(16)
    expect(next(app.model.frames[app.frame]) ~= nil).to_be(true)
    app.turn = 1
    app.render_view()
    app.draw(cv)
    -- saving writes every model; reading brings them back
    expect(cart.save_code(c, c.code)).to_be(true)
    local again = assert(cart.read(c.id, "user"))
    expect(again.voxel_files[c.info.voxels[1]] ~= nil).to_be(true)
    app.open(again)
    app.index = 2
    app.load()
    expect(app.model ~= nil).to_be(true)
  end)
end)

describe("voxel things in 3D", function()
  it("draw a thing's voxel model instead of a sprite", function()
    local inside = require("enter.inside")
    local c = fresh()
    c.info.voxels = { "forest_blob" }
    c.voxel_files = { forest_blob = bs.read("library/voxels/forest_blob.vox") }
    c.info.things.b.voxel = "forest_blob"
    c.info.things.g.voxel = "missing"
    inside.cart = c
    inside.voxels = {}
    local v = inside.voxel_of({ code = "b" })
    expect(v ~= nil and #v.frames == 2).to_be(true)
    expect(inside.voxel_of({ code = "g" })).to_be(nil)     -- unknown model: the sprite is used
    expect(inside.voxel_of({ code = "c" })).to_be(nil)
    expect(inside.voxel_of({ code = "b" })).to_be(v)      -- cached
  end)
end)

describe("music tracker", function()
  it("enters notes with keys and the mouse, on up to eight tracks", function()
    local app = require("kite.apps.music")
    local c = fresh()
    app.open(c)
    app.tracker = false
    tap(app, 4 + 9 * 47 + 4, 26)                           -- "view"
    expect(app.tracker).to_be(true)
    local s = c.info.songs[require("kite.ui").sorted_keys(c.info.songs)[app.selected]]
    app.cur, app.track = 0, 3
    key("Z", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    expect(app.note_at(3, 0)[2]).to_be(app.base + 12)
    expect(app.cur).to_be(1)
    key("Up", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    key("M", function() app.update(1 / 60, ptr(0, 0, false, false)) end)  -- replaces the note
    expect(app.note_at(3, 0)[2]).to_be(app.base + 23)
    key("Up", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    key("Delete", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    expect(app.note_at(3, 0)).to_be(nil)
    key("Right", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    key("Left", function() app.update(1 / 60, ptr(0, 0, false, false)) end)
    for _ = 1, 20 do key("Down", function() app.update(1 / 60, ptr(0, 0, false, false)) end) end
    expect(app.scroll > 0).to_be(true)
    tap(app, 36 + 54 * 7 + 3, 40 + 10 * 2 + 3)             -- click: track 8, third visible row
    expect(app.track).to_be(8)
    for t = 1, 8 do app.track = t; app.set_note(60 + t) end
    expect(#s.tracks).to_be(8)
    app.player = seq.new(s, c.info.instruments)
    app.update(0.1, ptr(0, 0, false, false))
    app.draw(cv)
    tap(app, 4 + 2 * 47 + 4, 26)                           -- "play" stops it
    tap(app, 4 + 9 * 47 + 4, 26)                           -- back to the piano roll
    expect(app.tracker).to_be(false)
    app.draw(cv)
    local empty = fresh()
    empty.info.songs = {}
    app.open(empty)
    app.tracker = true
    app.set_note(60)
    app.update(1 / 60, ptr(0, 0, false, false))
    expect(app.note_at(1, 0)).to_be(nil)
  end)
end)

describe("library v1", function()
  it("pages through big lists and sprite sheets", function()
    local app = require("kite.apps.library")
    local c = fresh()
    app.open(c)
    app.tab, app.page = "sprites", 0
    tap(app, 240 + 2, 172 + 2)                             -- next sheet page
    expect(app.page).to_be(1)
    tap(app, 216 + 2, 172 + 2)
    expect(app.page).to_be(0)
    app.draw(cv)
    app.tab, app.page = "voxels", 0
    tap(app, 48 + 2, 230 + 2)
    expect(app.page).to_be(1)
    tap(app, 10, 45)                                       -- first name on page 2
    expect(app.selected).to_be(52)
    app.draw(cv)
    tap(app, 4 + 2, 230 + 2)
    expect(app.page).to_be(0)
    app.tab, app.selected = "sprites", 1
  end)
end)

describe("sample library size", function()
  it("meets the v1.0 targets", function()
    local json = require("lib.json")
    local idx = json.decode(bs.read("library/sprites/index.json"))
    local sprites, anims = 0, 0
    for _, t in ipairs(idx.themes) do sprites, anims = sprites + #t.sprites, anims + #t.anims end
    expect(sprites >= 1000).to_be(true)
    expect(anims >= 200).to_be(true)
    local v = json.decode(bs.read("library/voxels/index.json"))
    expect(#v.models >= 300).to_be(true)
    expect(#v.animated >= 100).to_be(true)
    local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
    expect(count(json.decode(bs.read("library/sounds.json"))) >= 300).to_be(true)
    expect(count(json.decode(bs.read("library/instruments.json"))) >= 150).to_be(true)
    expect(#bs.list_dir("library/songs") >= 50).to_be(true)
    local carts = 0
    for _, e in ipairs(cart.list()) do if e.source == "sample" then carts = carts + 1 end end
    expect(carts >= 30).to_be(true)
  end)
end)
