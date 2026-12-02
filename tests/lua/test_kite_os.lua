local editor = require("kite.editor")
local keyboard = require("kite.keyboard")
local kos = require("kite.os")
local cart = require("kite.cart")
local i18n = require("i18n")

local function tick(dt) kos.update(dt or 1 / 60, {}, kos.touch); kos.draw(); bs.input_end_step() end
local function key(name) bs.inject_key(name, true); tick(); bs.inject_key(name, false); tick() end

describe("editor", function()
  it("edits text with indentation rules", function()
    local e = editor.new("def f():", "python")
    e.col = #e.lines[1] + 1
    e:newline()
    expect(e.lines[2]).to_be("    ")
    e:insert("x = 1\nreturn x")
    expect(e:text()).to_be("def f():\n    x = 1\n    return x\n")
    e.col = 5
    e:backspace()                              -- whole indent step
    expect(e.lines[3]).to_be("return x")
    e.col = 1
    e:backspace()                              -- join with previous line
    expect(e.row).to_be(2)
    e:delete()                                 -- delete char under cursor
    e.col = #e.lines[e.row] + 1
    e:delete()                                 -- join next line (none) is harmless
    e:move(0, 100)
    e:move(0, -100)
    e:move(1, 0)
    e:goto_line(99)
    expect(e.row).to_be(#e.lines)
    local empty = editor.new("", "asm")
    expect(#empty.lines).to_be(1)
    empty:backspace()
    empty:delete()
  end)

  it("moves across line ends and deletes forwards", function()
    local e = editor.new("ab\ncd")
    e.col = 3
    e:move(0, 1)
    expect(e.row).to_be(2)
    e:move(0, -1)
    expect(e.row).to_be(1)
    e.col = 3
    e:delete()
    expect(e.lines[1]).to_be("abcd")
  end)

  it("handles keys with repeat", function()
    local e = editor.new("hello", "python")
    bs.inject_text("X")
    bs.inject_key("Right", true)
    e:update(1 / 60)
    bs.input_end_step()
    for _ = 1, 40 do e:update(1 / 60); bs.input_end_step() end  -- held: repeats
    bs.inject_key("Right", false)
    e:update(1 / 60)
    bs.inject_key("Backspace", true)
    e:update(1 / 60)
    bs.inject_key("Backspace", false)
    bs.input_end_step()
    for _, k in ipairs({ "Return", "Tab", "Home", "End" }) do
      bs.inject_key(k, true); e:update(1 / 60); bs.inject_key(k, false); bs.input_end_step()
    end
    expect(#e.lines).to_be(2)
  end)

  it("highlights code", function()
    local e = editor.new("", "python")
    local parts = e:highlight("if x == 'a': # hi")
    expect(parts[1][2]).to_be(editor.colors.keyword)
    expect(parts[#parts][2]).to_be(editor.colors.comment)
    local a = editor.new("", "asm")
    local p = a:highlight("loop: MOV R0, 0x10 ; c")
    expect(p[#p][2]).to_be(editor.colors.comment)
    local cv = bs.texture_new(480, 270)
    local long = editor.new(string.rep("x", 100) .. "\n" .. string.rep("line\n", 50), "python")
    long.error_line = 1
    long:draw(cv, 0, 0, 480, 200)
    long:goto_line(45)
    long:draw(cv, 0, 0, 480, 200)
    long.row = 1
    long:draw(cv, 0, 0, 480, 200)
    long:click(100, 15, 0, 0)
    expect(long.row).to_be(2)
  end)
end)

describe("touch keyboard", function()
  it("lays out keys and turns taps into text", function()
    local keys = keyboard.layout(0, 190, 480)
    expect(#keys > 40).to_be(true)
    local k = keyboard.hit(keys, keys[1].x + 1, keys[1].y + 1)
    expect(k.label).to_be("1")
    expect(keyboard.hit(keys, -5, -5)).to_be(nil)
    expect(keyboard.press("<-")).to_be("backspace")
    expect(keyboard.press("enter")).to_be("newline")
    expect(keyboard.press("space")).to_be(" ")
    expect(keyboard.press("tab")).to_be("    ")
    expect(keyboard.press("^")).to_be(nil)
    keyboard.draw(bs.texture_new(480, 270), keys)
    expect(keyboard.press("a")).to_be("A")
    expect(keyboard.press("a")).to_be("a")
  end)
end)

describe("KITE OS", function()
  it("walks through desktop, carts, editor, run and asm", function()
    i18n.set("en")
    kos.init()
    tick()
    expect(kos.view).to_be("desktop")
    kos.click(30 + 86 + 5, 90)                     -- Code without a cart
    expect(kos.message).to_be(i18n.t("os.no_cart"))
    kos.click(30 + 86 * 2 + 5, 90)                 -- Art without a cart
    kos.click(30 + 86 * 3 + 5, 154)                -- Run without a cart
    kos.save()
    kos.show_asm()
    kos.click(35, 90)                              -- Carts
    expect(kos.view).to_be("carts")
    key("Down"); key("Up")
    tick()
    kos.click(20, 30 + 14 * 50)                    -- empty row
    local garden
    for i, c in ipairs(kos.carts) do if c.id == "pixel_garden" then garden = i end end
    kos.selected = garden                          -- show garden's page
    kos.click(20, 30 + (garden - 1) % 15 * 14 + 2)
    expect(kos.view).to_be("editor")
    kos.selected = 1
    kos.click(100, 40)                             -- place the cursor
    kos.touch = true
    tick()
    local keys = keyboard.layout(0, kos.H - keyboard.h, kos.W)
    for _, label in ipairs({ "a", "<-", "enter", "<-", "^" }) do
      for _, k in ipairs(keys) do if k.label == label then kos.click(k.x + 1, k.y + 1) end end
    end
    kos.click(1, kos.H - keyboard.h + 1 + 200)     -- outside every key
    kos.touch = false
    kos.run()
    expect(kos.view).to_be("run")
    tick()
    kos.machine:load("python", "x = 1 / 0", false) -- runtime error while running -> editor
    tick()
    expect(kos.view).to_be("editor")
    kos.editor:set_text("def broken(:\n")
    kos.run()
    expect(kos.editor.error_line).to_be(1)
    kos.show_asm()
    kos.editor:set_text("x = 1\n")
    kos.show_asm()
    expect(kos.view).to_be("asm")
    key("Down"); key("Up"); key("PageDown")
    tick()
    key("Escape")
    expect(kos.view).to_be("editor")
    key("F7")
    expect(kos.view).to_be("asm")
    kos.click(kos.W - 30, 8)                       -- Back button
    expect(kos.view).to_be("editor")
    kos.touch = true
    kos.run()
    tick()
    kos.touch = false
    key("Escape")
    key("Escape")
    expect(kos.view).to_be("desktop")
    key("Return")
    expect(kos.view).to_be("carts")
    for i, c in ipairs(kos.carts) do if c.id == "bug_catcher" then kos.selected = i end end
    key("Return")
    expect(kos.view).to_be("blocks")             -- Bug Catcher is a Blocks cart
    key("Escape")
    kos.click(30 + 86 * 4 + 5, 154)                -- Off
    expect(kos.quit).to_be(true)
  end)

  it("reports broken carts and save failures", function()
    kos.init()
    kos.cart = assert(cart.read("pixel_garden", "sample"))
    kos.editor = editor.new("print(1)", "python")
    local real = cart.save_code
    cart.save_code = function() return false end
    kos.save()
    expect(kos.message).to_be(i18n.t("os.save_failed"))
    cart.save_code = real
    kos.cart.info.things = {}
    kos.run()
    expect(kos.message:find("Still missing") ~= nil).to_be(true)
    local real_read = bs.read
    bs.read = function(p) if p == "kite/kit.py" then return "x = (" end return real_read(p) end
    kos.run()
    bs.read = real_read
    expect(kos.message:find("Game Kit") ~= nil).to_be(true)
    local orig = cart.read
    cart.read = function() return nil, "broken cart" end
    kos.view = "carts"
    kos.carts = { { id = "x", source = "sample" } }
    kos.click(20, 32)
    cart.read = orig
    expect(kos.message).to_be("broken cart")
  end)
end)

describe("cart files", function()
  it("reports missing and broken files", function()
    local c, err = cart.read("nope", "sample")
    expect(c).to_be(nil)
    expect(err).to_be("cart.json is missing")
    bs.user_write("carts/bad/cart.json", "{oops")
    c, err = cart.read("bad", "user")
    expect(err:find("cart.json") ~= nil).to_be(true)
    bs.user_write("carts/bad/cart.json", '{"levels": ["gone"]}')
    c, err = cart.read("bad", "user")
    expect(err:find("gone") ~= nil).to_be(true)
    bs.user_write("carts/bad/cart.json", '{"language": "asm"}')
    c = cart.read("bad", "user")
    expect(c.lang).to_be("asm")
    expect(c.code_file).to_be("main.asm")
    expect(#cart.checklist(c)).to_be(4)
    local m = bs.kite_new()
    c.code = "JMP nowhere"
    local ok = cart.boot(m, c)
    expect(ok).to_be(false)
    c.code = "HALT"
    expect(cart.boot(m, c)).to_be(true)
    expect(cart.save_code(c, "HALT ; saved")).to_be(true)
    local listed = false
    for _, e in ipairs(cart.list()) do if e.id == "bad" and e.source == "user" then listed = true end end
    expect(listed).to_be(true)
    bs.user_remove("carts/bad/main.asm")
  end)
end)

describe("KITE OS with blocks", function()
  local json = require("lib.json")
  local function blocks_cart(program)
    kos.init()
    local c = { id = "blk", source = "sample", lang = "blocks", info = { title = "Blk", language = "blocks" },
                levels = {}, code = json.encode(program), code_file = "main.blocks" }
    kos.cart = c
    kos.editor = require("kite.blocks.editor").new(c.code, c.info)
    kos.view = kos.code_view()
    return c
  end
  it("marks the block behind a compile error and a runtime error", function()
    local bad = { op = "var_set", args = { "ghost", 1 } }
    blocks_cart({ scripts = { { x = 0, y = 0, blocks = { { op = "ev_start", args = {} }, bad } } } })
    expect(kos.view).to_be("blocks")
    kos.run()
    expect(kos.view).to_be("blocks")
    expect(kos.editor.error_block).to_be(kos.editor.program.scripts[1].blocks[2])
    -- runtime: dividing by zero every frame
    local div = { op = "pl_speed", args = { { op = "op_math", args = { 1, "/", 0 } } } }
    blocks_cart({ scripts = { { x = 0, y = 0, blocks = { { op = "ev_frame", args = {} }, div } } } })
    kos.cart.levels = {}
    kos.run()
    for _ = 1, 3 do tick() end
    expect(kos.view).to_be("blocks")
    expect(kos.editor.error_block).to_be(kos.editor.program.scripts[1].blocks[2])
    kos.show_asm()
    expect(kos.view).to_be("asm")
    key("Escape")
    expect(kos.view).to_be("blocks")
  end)

  it("toggles the Python view and converts to Python after asking", function()
    blocks_cart({ scripts = { { x = 0, y = 0, blocks = { { op = "ev_start", args = {} }, { op = "pl_speed", args = { 2 } } } } } })
    tick()
    kos.click(kos.W - 3 * 66 + 30, 8)        -- Python
    expect(kos.editor.show_python).to_be(true)
    tick()
    kos.click(kos.W - 2 * 66 + 30, 8)        -- Convert: asks first
    expect(kos.convert_armed).to_be(true)
    expect(kos.view).to_be("blocks")
    kos.click(kos.W - 2 * 66 + 30, 8)        -- ...then converts
    expect(kos.view).to_be("editor")
    expect(kos.cart.lang).to_be("python")
    expect(kos.editor:text():find("player.speed = 2", 1, true) ~= nil).to_be(true)
    -- a cart that does not compile cannot be converted
    blocks_cart({ scripts = { { x = 0, y = 0, blocks = { { op = "ev_start", args = {} }, { op = "pl_speed", args = { "x" } } } } } })
    kos.convert(); kos.convert()
    expect(kos.view).to_be("blocks")
    -- Escape closes an open field before it leaves the editor
    kos.editor.edit = { kind = "num", value = "" }
    key("Escape")
    expect(kos.view).to_be("blocks")
    -- Ctrl+R runs from the blocks view
    kos.editor.edit = nil
    bs.inject_key("Left Ctrl", true)
    key("R")
    bs.inject_key("Left Ctrl", false)
    tick()
    expect(kos.view).to_be("blocks")      -- the broken cart reports instead of running
  end)

  it("opens blocks carts from the list and from the desktop", function()
    kos.init()
    local entry
    for _, c in ipairs(cart.list()) do if c.id == "garden_blocks" then entry = c end end
    kos.view, kos.carts = "carts", { entry }
    kos.selected = 1
    key("Return")
    expect(kos.view).to_be("blocks")
    key("Escape")
    expect(kos.view).to_be("desktop")
    kos.click(14 + 76 + 5, 85)                -- Code
    expect(kos.view).to_be("blocks")
    bs.inject_key("Left Ctrl", true)
    key("S")
    bs.inject_key("Left Ctrl", false)
    tick()
    expect(kos.cart.source).to_be("user")
  end)
end)
