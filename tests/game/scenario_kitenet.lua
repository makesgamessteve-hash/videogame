-- Publish Pixel Garden, go to bed, wake up to reviews and coins, then buy decorations.
local T = require("lib")

return function()
  local game = require("main")
  local kos = require("kite.os")
  local progress = require("progress")
  local cart = require("kite.cart")
  require("i18n").set("en")
  progress.reset()
  require("story").after_lightning()
  progress.get().coins = 60
  kos.cart = assert(cart.read("pixel_garden", "sample"))
  kos.editor = require("kite.editor").new(kos.cart.code, "python")
  game.mode = "computer"
  kos.open_app("net")
  local net = require("kite.apps.net")
  net.update(0, { x = 10, y = 205, pressed = true, down = true })   -- Publish!
  T.expect(#progress.get().pending == 1, "queued for tonight")
  kos.quit = true
  T.wait(2)
  T.expect(game.mode == "room", "stood up")
  -- go to bed
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.6, 2.5, math.pi / 2, 0.7
  T.wait(2)
  T.press("E")
  T.expect(game.mode == "sleep", "sleeping")
  T.wait(10)
  T.shot("night")
  local waited = 0
  while game.mode == "sleep" and waited < 2000 do T.wait(10); waited = waited + 10 end
  T.expect(game.mode == "room", "morning")
  local d = progress.get()
  T.expect(d.day == 2, "day 2")
  T.expect(#d.published[1].reviews == 5, "five reviews")
  T.expect(d.coins > 60, "earned coins")
  for _, r in ipairs(d.published[1].reviews) do bs.log(r.name .. " " .. r.stars .. " " .. r.key) end
  -- shop
  game.mode = "computer"
  kos.quit = false
  net.tab = "shop"
  for i = 2, 4 do net.update(0, { x = 10, y = 44 + (i - 1) * 12 + 2, pressed = true, down = true }) end
  T.expect(progress.owns("decor_lamp") and progress.owns("decor_plant"), "decorations bought")
  net.tab = "games"
  kos.draw()
  T.shot("kitenet_games")
  kos.quit = true
  T.wait(2)
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.0, 2.2, math.pi * 0.15, 0.1
  T.wait(3)
  T.shot("room_decor")
end
