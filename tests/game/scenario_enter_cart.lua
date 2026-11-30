-- After the lightning: open Dungeon Dash on the KITE-16, run it, press Enter and play it from inside.
local T = require("lib")

return function()
  local game = require("main")
  local kos = require("kite.os")
  local inside = require("enter.inside")
  local progress = require("progress")
  require("i18n").set("en")
  progress.reset()
  require("story").after_lightning()
  progress.get().day = 2
  kos.cart = assert(require("kite.cart").read("dungeon_dash", "sample"))
  kos.editor = require("kite.editor").new(kos.cart.code, "python")
  game.mode = "computer"
  kos.run()
  T.wait(2)
  local enter
  for _, b in ipairs({ { 480 - 66 * 3 + 2, 4 } }) do enter = b end
  kos.click(enter[1], enter[2])
  T.wait(2)
  T.expect(game.mode == "inside", "inside Dungeon Dash")
  T.wait(5)
  T.shot("dungeon_inside")
  bs.inject_mouse_move(-400, 0)
  T.hold("W", 1.0)
  T.shot("dungeon_walk")
  T.press("Escape")
  T.wait(2)
  T.expect(game.mode == "computer", "back at the KITE-16")
  T.expect(inside.result == "left", "left the game")
end
