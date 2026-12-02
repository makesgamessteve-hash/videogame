local E = require("kite.blocks.editor")
local json = require("lib.json")

local INFO = { title = "T", things = { s = { name = "Slime" }, c = { name = "Coin" } } }

local function drag(e, x0, y0, x1, y1)
  if type(x0) == "table" then x0, y0, x1, y1 = x0[1], x0[2], y0[1], y0[2] end
  e:press(x0, y0)
  e:move((x0 + x1) / 2, (y0 + y1) / 2)
  e:move(x1, y1)
  e:release(x1, y1)
end

local function pal(e, op)
  for _, b in ipairs(e:palette_layout().boxes) do if b.block.op == op then return b.x + 3, b.y + 4 end end
end

-- workspace coordinates → canvas coordinates
local function ws(e, x, y)
  local a = e:areas()
  return x - e.ws_x + a.ws.x, y - e.ws_y + a.ws.y
end
local function at(e, x, y) return { ws(e, x, y) } end

local function find(e, pred)
  for _, b in ipairs(e:layout().boxes) do if pred(b) then return b end end
end

local function slot(e, block, i)
  for _, s in ipairs(e:layout().slots) do if s.block == block and s.slot == i then return s end end
end

describe("blocks editor", function()
  it("starts empty from broken text and round-trips JSON", function()
    local e = E.new("not json")
    expect(#e.program.scripts).to_be(0)
    e = E.new('"just a string"')
    expect(e:text():find('"scripts"') ~= nil).to_be(true)
    local again = E.new(e:text(), INFO)
    expect(again.program.version).to_be(1)
  end)

  it("builds a program by dragging from the palette", function()
    local e = E.new("{}", INFO)
    local x, y = pal(e, "ev_start")
    drag(e, x, y, 260, 60)
    expect(#e.program.scripts).to_be(1)
    local s = e.program.scripts[1]
    expect(s.blocks[1].op).to_be("ev_start")
    -- a statement snaps under the hat
    e.cat = "player"
    x, y = pal(e, "pl_speed")
    local hat = find(e, function(b) return b.block == s.blocks[1] end)
    drag(e, x, y, ws(e, hat.x + 3, hat.y + hat.h + 4))
    expect(#s.blocks).to_be(2)
    -- a repeat block, then a say block into its C-slot
    e.cat = "control"
    x, y = pal(e, "ct_repeat")
    local last = find(e, function(b) return b.block == s.blocks[2] end)
    drag(e, x, y, ws(e, last.x + 3, last.y + last.h + 4))
    expect(s.blocks[3].op).to_be("ct_repeat")
    e.cat = "looks"
    x, y = pal(e, "lk_say")
    local rep = find(e, function(b) return b.block == s.blocks[3] end)
    drag(e, x, y, ws(e, rep.x + 13, rep.y + rep.h + 4))
    expect(#s.blocks[3].body).to_be(1)
    -- a reporter into the say's text slot
    e.cat = "game"
    x, y = pal(e, "gm_score_get")
    local sl = slot(e, s.blocks[3].body[1], 1)
    drag(e, x, y, ws(e, sl.x + 2, sl.y + 2))
    expect(s.blocks[3].body[1].args[1].op).to_be("gm_score_get")
    -- a boolean does not fit a number slot: it stays loose
    e.cat = "operators"
    x, y = pal(e, "op_not")
    sl = slot(e, s.blocks[2], 1)
    drag(e, x, y, ws(e, sl.x + 2, sl.y + 2))
    expect(#e.program.scripts).to_be(2)
    expect(e:python().code:find("for count in range", 1, true) ~= nil).to_be(true)
    expect(e.dirty).to_be(true)
  end)

  it("moves, unplugs and deletes blocks", function()
    local B = function(op, args, body) return { op = op, args = args or {}, body = body } end
    local say = B("lk_say", { B("gm_score_get") })
    local e = E.new(json.encode({ scripts = { { x = 10, y = 10, blocks = { B("ev_frame"), B("pl_speed", { 2 }), say } } } }), INFO)
    local s = e.program.scripts[1]
    -- pull the reporter out of the slot: it becomes its own (loose) script
    local rep = find(e, function(b) return b.parent ~= nil end)
    drag(e, at(e, rep.x + 2, rep.y + 2), at(e, 200, 150))
    expect(#e.program.scripts).to_be(2)
    -- drag the speed block (and the say below it) away from the hat
    local speed = find(e, function(b) return b.block == s.blocks[2] end)
    drag(e, at(e, speed.x + 2, speed.y + 2), at(e, 120, 180))
    expect(#s.blocks).to_be(1)
    local loose = e.program.scripts[3]
    expect(#loose.blocks).to_be(2)
    expect(e:layout().boxes[1].loose).to_be(false)
    -- put it back on top of... itself? no: put the hat on nothing, then stack the loose one above a statement
    local first = find(e, function(b) return b.block == loose.blocks[1] end)
    e.cat = "game"
    local x, y = pal(e, "gm_next")
    drag(e, x, y, ws(e, first.x + 2, first.y - 1))
    expect(loose.blocks[1].op).to_be("gm_next")
    -- drop the loose stack onto the trash
    first = find(e, function(b) return b.block == loose.blocks[1] end)
    local a = e:areas()
    drag(e, at(e, first.x + 2, first.y + 2), { a.trash.x + 5, a.trash.y + 5 })
    expect(#e.program.scripts).to_be(2)
    -- and a hat back onto the palette
    local hat = find(e, function(b) return b.block == s.blocks[1] end)
    drag(e, at(e, hat.x + 2, hat.y + 6), { 20, 120 })
    expect(#e.program.scripts).to_be(1)
  end)

  it("edits numbers, text and choices", function()
    local B = function(op, args) return { op = op, args = args or {} } end
    local e = E.new(json.encode({ vars = {}, scripts = { { x = 10, y = 10, blocks = {
      B("ev_button", { "A" }), B("pl_speed", { 1 }), B("lk_say", { "hi" }), B("gm_spawn", { "s", 1, 1 }),
      B("var_set", {}), B("op_math") } } } }), INFO)
    local s = e.program.scripts[1]
    local function tap(block, i)
      local sl = slot(e, block, i)
      local x, y = ws(e, sl.x + 2, sl.y + 2)
      e:press(x, y); e:release(x, y)
    end
    tap(s.blocks[1], 1)                         -- button cycles A -> B
    expect(s.blocks[1].args[1]).to_be("B")
    tap(s.blocks[4], 1)                         -- thing cycles s -> (sorted) next
    expect(s.blocks[4].args[1]).to_be("c")
    tap(s.blocks[2], 1)                         -- number pad
    expect(e.edit.kind).to_be("num")
    for _, k in ipairs(e:edit_keys()) do
      if k.label == "<-" then e:press(k.x + 1, k.y + 1); e:release(k.x + 1, k.y + 1) end
    end
    for _, label in ipairs({ "2", ".", "5", "x" }) do e:edit_press(label) end
    local ok = e:edit_keys()[#e:edit_keys()]
    e:press(ok.x + 1, ok.y + 1)
    expect(s.blocks[2].args[1]).to_be(2.5)
    tap(s.blocks[3], 1)                         -- text with the on-screen keyboard
    expect(e.edit.kind).to_be("text")
    e:edit_press("<-"); e:edit_press("<-")
    e:edit_press("^"); e:edit_press("y"); e:edit_press("o"); e:edit_press("<-"); e:edit_press("o"); e:edit_press("space")
    e:edit_press("enter")
    expect(s.blocks[3].args[1]).to_be("Yo ")
    tap(s.blocks[5], 1)                         -- no variables yet: asks for a new one
    expect(e.edit.kind).to_be("newvar")
    bs.inject_text("lives")
    e:update(0.016, { x = 0, y = 0 })
    bs.input_end_step()
    bs.inject_key("Return", true)
    e:update(0.016, { x = 0, y = 0 })
    bs.inject_key("Return", false)
    bs.input_end_step()
    expect(e.program.vars[1]).to_be("lives")
    tap(s.blocks[5], 1)
    expect(s.blocks[5].args[1]).to_be("lives")
    e:ask_new_var(); e.edit.value = "lives"; e:finish_edit()  -- duplicates are ignored
    e:ask_new_var(); e.edit.value = "  "; e:finish_edit()     -- so are blank names
    expect(#e.program.vars).to_be(1)
    tap(s.blocks[6], 2)                         -- operator cycles + -> -
    expect(s.blocks[6].args[2]).to_be("-")
    tap(s.blocks[2], 1)                         -- tapping outside closes (and keeps) the field
    e:press(5, 100)
    expect(e.edit).to_be(nil)
    tap(s.blocks[2], 1)
    bs.inject_key("Escape", true); e:update(0.016, { x = 0, y = 0 }); bs.inject_key("Escape", false); bs.input_end_step()
    expect(e.edit).to_be(nil)
    tap(s.blocks[2], 1)
    bs.inject_key("Backspace", true); e:update(0.016, { x = 0, y = 0 }); bs.inject_key("Backspace", false); bs.input_end_step()
    expect(e.edit.value).to_be("2.")
    e:finish_edit()
    expect(s.blocks[2].args[1]).to_be(2)
    -- the + New variable button in the palette
    e.cat = "vars"
    local nv = e:palette_layout().new_var
    e:press(nv.x + 1, nv.y + 1)
    expect(e.edit.kind).to_be("newvar")
    e.edit = nil
  end)

  it("scrolls, shows Python, marks errors and draws", function()
    local B = function(op, args) return { op = op, args = args or {} } end
    local bad = B("var_set", { "ghost", 1 })
    local e = E.new(json.encode({ scripts = { { x = 10, y = 10, blocks = { B("ev_frame"), bad } } } }), INFO)
    e.cat = "sound"
    drag(e, 100, 255, 100, 205)            -- empty palette space scrolls the palette
    expect(e.pal_top).to_be(50)
    drag(e, 400, 200, 380, 190)            -- empty workspace pans
    expect(e.ws_x).to_be(20)
    e:toggle_python()
    expect(e.compiled).to_be(nil)
    expect(e.error_block).to_be(e.program.scripts[1].blocks[2])
    e:draw(bs.texture_new(480, 270))
    e.program.vars = { "ghost" }
    e:python()
    e.selected = e.program.scripts[1].blocks[2]
    drag(e, 400, 200, 390, 150)            -- the Python pane scrolls both ways
    expect(e.py_top).to_be(50)
    expect(e.py_left).to_be(10)
    e:draw(bs.texture_new(480, 270))
    e:toggle_python()
    e:mark_error(e.program.scripts[1].blocks[2])
    expect(e.ws_x).to_be(-10)
    e:mark_error(nil)
    e:press(200, 100)                      -- start dragging a block: draw shows it floating
    e:move(230, 120)
    e:draw(bs.texture_new(480, 270))
    e:release(230, 120)
    e.edit = { kind = "num", value = "1" }
    e:draw(bs.texture_new(480, 270))
    e.edit = { kind = "text", value = "x" }
    e:draw(bs.texture_new(480, 270))
    e.edit = nil
    e:press(10, 25)                        -- a category tab
    expect(e.cat).to_be("events")
    e:press(30, 26)
    e:release(30, 26)
  end)

  it("follows a gamepad cursor", function()
    local e = E.new("{}", INFO)
    bs.inject_pad_button("dpright", true)
    bs.input_end_step()
    local p = e:pointer({ x = 0, y = 0 }, { false, true, false, true, true, false })
    expect(p.x).to_be(243)
    expect(p.pressed).to_be(true)
    p = e:pointer({ x = 0, y = 0 }, { true, false, true, false, true, false })
    expect(p.pressed).to_be(false)
    e.edit = { kind = "num", value = "" }
    e:pointer({ x = 0, y = 0 }, { false, false, false, false, false, true })
    expect(e.edit).to_be(nil)
    e:draw(bs.texture_new(480, 270))
    bs.inject_pad_button("dpright", false)
    bs.inject_mouse_move(1, 1)
    bs.input_end_step()
    e:pointer({ x = 0, y = 0 }, {})
    expect(e.pad_cursor).to_be(false)
  end)

  it("offers the blocks made with define", function()
    local B = function(op, args) return { op = op, args = args or {} } end
    local call = B("fn_call", { "jump" })
    local e = E.new(json.encode({ scripts = { { x = 10, y = 10, blocks = { B("fn_def", { "jump" }) } },
      { x = 10, y = 60, blocks = { B("fn_def", { "spin" }) } }, { x = 10, y = 110, blocks = { B("ev_frame"), call } } } }), INFO)
    e.cat = "funcs"
    local pl = e:palette_layout()
    expect(pl.boxes[2].block.args[1]).to_be("jump")
    call = e.program.scripts[3].blocks[2]
    e:open_field(slot(e, call, 1))
    expect(call.args[1]).to_be("spin")
    e:draw(bs.texture_new(480, 270))
  end)
end)
