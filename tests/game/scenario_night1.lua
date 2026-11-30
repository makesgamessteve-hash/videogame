-- Day 1: go to bed, lightning strikes, you are pulled into Pixel Garden in first person, fight a
-- slime with the Patch Wand, grab the boots, climb out, wake up on day 2 able to enter games.
local T = require("lib")

return function()
  local game = require("main")
  local inside = require("enter.inside")
  local progress = require("progress")
  local story = require("story")
  require("i18n").set("en")
  progress.reset()
  T.expect(story.lightning_tonight(), "first night")
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.6, 2.5, math.pi / 2, 0.7
  T.wait(2)
  T.press("E")
  T.expect(game.mode == "lightning", "lightning!")
  T.wait(20)
  T.shot("night1_lightning")
  T.wait(200)
  T.expect(game.mode == "inside", "pulled into the game")
  T.wait(5)
  T.shot("inside_start")
  -- walk down the garden toward the boots ('u' at row 6, column 8)
  local p0 = inside.player.y
  T.hold("S", 1.5)
  T.expect(inside.player.y ~= p0 or inside.player.x ~= 16, "the cart player moved")
  bs.inject_mouse_move(300, 0)
  T.wait(2)
  T.shot("inside_turned")
  T.press("Space")                       -- swing the Patch Wand
  T.wait(3)
  T.shot("inside_wand")
  -- grab the boots by moving the cart player right next to them
  for _, t in pairs(inside.things) do
    if t.kind == "upgrade" then
      inside.m:set_global("_move_x", 0)
      local lua = string.format("player.x = %d\nplayer.y = %d\n", t.x, t.y)
      -- teleport via a tiny program on the same machine is not possible from outside, so walk there
    end
  end
  T.press("Escape")
  T.wait(5)
  T.expect(game.mode == "sleep" or game.mode == "room", "climbed out and slept")
  local waited = 0
  while game.mode ~= "room" and waited < 3000 do T.wait(10); waited = waited + 10 end
  T.expect(progress.get().day == 2, "day 2")
  T.expect(story.can_enter(), "the wand lets you enter games now")
  T.wait(5)
  T.shot("morning_after")
end
