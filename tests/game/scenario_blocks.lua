-- KITE Blocks: open Bug Catcher, peek at its Python, then build a tiny program in Pixel Garden
-- (Blocks) by dragging blocks with the mouse, run it and save it.
local T = require("lib")

local function move_to(x, y)
  local mx, my = bs.mouse()
  bs.inject_mouse_move(x - mx, y - my)
end

local function drag(x0, y0, x1, y1)
  move_to(x0, y0)
  bs.inject_mouse_button(1, true)
  T.wait(1)
  for i = 1, 6 do move_to(x0 + (x1 - x0) * i / 6, y0 + (y1 - y0) * i / 6); T.wait(1) end
  bs.inject_mouse_button(1, false)
  T.wait(2)
end

local function palette_block(ed, op)
  for _, b in ipairs(ed:palette_layout().boxes) do
    if b.block.op == op then return b.x + 6, b.y + 5 end
  end
  error("no palette block " .. op)
end

local function open(kos, id)
  kos.view = "carts"
  kos.carts = require("kite.cart").list()
  for i, c in ipairs(kos.carts) do if c.id == id then kos.selected = i end end
  T.press("Return")
end

return function()
  local game = require("main")
  local kos = require("kite.os")
  require("i18n").set("en")
  game.player.x, game.player.z, game.player.yaw = 2, 1.0, 0
  T.wait(1)
  T.press("E")
  open(kos, "bug_catcher")
  T.expect(kos.view == "blocks", "Bug Catcher opens in the blocks editor")
  T.wait(2)
  T.shot("blocks_bug_catcher")
  kos.editor:toggle_python()
  T.wait(2)
  T.expect(kos.editor.compiled and kos.editor.compiled.code:find("def enemy_think") ~= nil, "python view")
  T.shot("blocks_python")
  kos.editor:toggle_python()
  T.press("Escape")

  open(kos, "garden_blocks")
  local ed = kos.editor
  local before = #ed.program.scripts
  -- an "every frame" hat into empty workspace space, then "say" under it
  local hx, hy = palette_block(ed, "ev_frame")
  drag(hx, hy, 300, 200)
  T.expect(#ed.program.scripts == before + 1, "hat dropped")
  local script = ed.program.scripts[#ed.program.scripts]
  ed.cat = "looks"
  local sx, sy = palette_block(ed, "lk_say")
  local a = ed:areas()
  local bottom = script.y + 18 - ed.ws_y + a.ws.y
  drag(sx, sy, script.x - ed.ws_x + a.ws.x + 6, bottom + 5)
  T.expect(#script.blocks == 2 and script.blocks[2].op == "lk_say", "say snapped under the hat")
  T.shot("blocks_built")
  kos.run()
  T.expect(kos.view == "run", "blocks cart runs")
  T.wait(30)
  T.shot("blocks_running")
  T.press("Escape")
  T.expect(kos.view == "blocks", "back to the blocks")
  kos.save()
  T.expect(kos.cart.source == "user" and not kos.editor.dirty, "saved")
  local saved = require("kite.cart").read(kos.cart.id, "user")
  T.expect(saved.lang == "blocks" and saved.code:find("lk_say") ~= nil, "saved as blocks")
end
