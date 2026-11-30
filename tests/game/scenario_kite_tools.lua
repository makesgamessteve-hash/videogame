-- The creative tools: open Dungeon Dash, paint a sprite, animate, edit a level, make sounds and
-- music, take things from the library, run the cart (music starts) and save everything.
local T = require("lib")

local function click(x, y)
  bs.inject_mouse_move(x - select(1, bs.mouse()), y - select(2, bs.mouse()))
  bs.inject_mouse_button(1, true)
  T.wait(1)
  bs.inject_mouse_button(1, false)
  T.wait(1)
end

return function()
  local game = require("main")
  local kos = require("kite.os")
  require("i18n").set("en")
  game.player.x, game.player.z, game.player.yaw = 2, 1.0, 0
  T.wait(1)
  T.press("E")
  kos.view = "carts"
  kos.carts = require("kite.cart").list()
  for i, c in ipairs(kos.carts) do if c.id == "dungeon_dash" then kos.selected = i end end
  T.press("Return")
  T.expect(kos.view == "editor", "Dungeon Dash open")
  local shots = { "art", "anim", "level", "sound", "music", "library" }
  for _, name in ipairs(shots) do
    kos.open_app(name)
    T.expect(kos.view == "app", name .. " open")
    T.wait(2)
    T.shot("tool_" .. name)
  end
  -- paint a pixel in the sprite editor
  kos.open_app("art")
  local before = bs.texture_get(kos.cart.sheet, 0, 0)
  click(9, 25)
  T.expect(bs.texture_get(kos.cart.sheet, 0, 0) ~= before or before == require("kite.ui").color(7), "painted")
  -- add a note in the music editor
  kos.open_app("music")
  local song = kos.cart.info.songs.dungeon_walk
  local n = #song.tracks[1].notes
  click(40, 44)
  T.expect(#song.tracks[1].notes ~= n, "note toggled")
  -- run the cart: it asks for its music
  kos.run()
  T.expect(kos.view == "run", "running")
  T.wait(10)
  T.expect(kos.player ~= nil, "music playing")
  T.shot("dungeon_dash_running")
  T.press("Escape")
  kos.save()
  T.expect(kos.cart.source == "user" and not kos.cart.dirty, "saved")
end
