-- Looks around the bedroom at night and by day; checks lighting differences and effects.
local T = require("lib")

local function look(game, x, z, yaw, pitch)
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = x, z, yaw, pitch or 0
end

return function()
  local game = require("main")
  T.wait(30) -- let the candle flame build up
  T.expect(bs.particle_count() > 10, "candle emits fire and smoke")
  look(game, 2.2, 2.4, math.pi * 0.62, 0.15)
  T.wait(2)
  T.shot("tour_window_night")
  look(game, 1.6, 1.8, math.pi * 0.75, 0.35)
  T.wait(2)
  T.shot("tour_bed_cat")
  look(game, 1.3, 1.6, -math.pi * 0.5, -0.05)
  T.wait(2)
  T.shot("tour_shelf_candle")
  game.clock = 14
  look(game, 2.2, 2.4, math.pi * 0.62, 0.15)
  T.wait(2)
  T.shot("tour_window_day")
  game.clock = 21.5
end
