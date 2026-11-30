-- Creative tools II: build a voxel model, write music in the tracker, shape a Synth v2 sound,
-- then use the level editor's 3D button to walk into the level.
local T = require("lib")

return function()
  local game = require("main")
  local kos = require("kite.os")
  require("i18n").set("en")
  game.player.x, game.player.z, game.player.yaw = 2, 1.0, 0
  T.wait(1)
  T.press("E")
  kos.view = "carts"
  kos.carts = require("kite.cart").list()
  for i, c in ipairs(kos.carts) do if c.id == "crystal_caves" then kos.selected = i end end
  T.press("Return")
  T.expect(kos.view == "editor", "Crystal Caves open")
  -- voxel editor: extrude the hero sprite into a model and turn it
  kos.open_app("voxel")
  local vapp = kos.app
  require("kite.apps.sprites").cell = 29
  vapp.extrude()
  vapp.turn = 1
  vapp.dirty_view = true
  T.wait(2)
  T.expect(next(vapp.model.frames[1]) ~= nil, "extruded")
  T.shot("tool_voxel")
  -- tracker
  kos.open_app("music")
  kos.app.tracker = true
  T.wait(2)
  T.shot("tool_tracker")
  -- synth v2 sliders
  kos.open_app("sound")
  kos.app.tab = "instruments"
  T.wait(2)
  T.shot("tool_synth")
  -- peek in 3D from the level editor
  kos.open_app("level")
  kos.app.level = 2
  kos.app.message = "peek"
  T.wait(3)
  local inside = require("enter.inside")
  T.expect(game.mode == "inside", "walking inside the level: " .. tostring(game.mode) .. " " .. tostring(inside.error and inside.error[1]) .. " peek=" .. tostring(kos.peek_level) .. " view=" .. kos.view)
  T.wait(30)
  T.shot("peek_3d")
  T.press("Escape")
  T.wait(5)
end
