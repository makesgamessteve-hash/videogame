-- Night 4: the colourful storm. Go outside, fix every Glitchling and the boss with the Patch Wand,
-- and wake up to a safe village.
local T = require("lib")

return function()
  local game = require("main")
  local outside = require("storm.outside")
  local glitch = require("storm.glitchlings")
  local progress = require("progress")
  local story = require("story")
  require("i18n").set("en")
  progress.reset()
  story.after_lightning()
  progress.get().day = 4
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.6, 2.5, math.pi / 2, 0.7
  T.wait(2)
  T.press("E")
  T.expect(game.storm_pending, "the storm is coming")
  T.wait(30)
  T.shot("storm_bedroom")
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 0.95, 2.8, math.pi, 0.1
  T.wait(2)
  T.expect(game.target and game.target.id == "door", "looking at the door")
  T.press("E")
  T.expect(game.mode == "outside" and outside.storm, "outside in the storm")
  T.wait(30)
  T.shot("storm_street")
  T.wait(400)
  local g1 = glitch.list[1]
  if g1 then
    local p = outside.player
    p.x, p.z = g1.x, g1.z + 4
    p.yaw, p.pitch = 0, 0.05            -- face north toward it
    T.wait(2)
    T.shot("storm_glitchlings")
  end
  -- fight: stand next to the nearest glitchling, face it and swing
  local frames = 0
  while game.mode == "outside" and frames < 6000 do
    local p = outside.player
    local target
    for _, g in ipairs(glitch.list) do if g.alive then target = g; break end end
    if target then
      p.x, p.z = target.x + 1.0, target.z
      p.yaw = -math.pi / 2              -- face west, toward the glitchling
      bs.inject_key("Space", true)
      T.wait(1)
      bs.inject_key("Space", false)
      T.wait(18)
      frames = frames + 19
      if target.boss and frames % 190 == 0 then T.shot("storm_boss") end
    else
      T.wait(10)
      frames = frames + 10
    end
  end
  T.expect(outside.result == "won", "the storm is over")
  local waited = 0
  while game.mode ~= "room" and waited < 3000 do T.wait(10); waited = waited + 10 end
  T.expect(progress.get().day == 5, "a new day")
  T.expect(story.state().storm_done, "story remembers the storm")
  -- the village by day
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 0.95, 2.8, math.pi, 0.1
  T.wait(2)
  T.press("E")
  T.expect(game.mode == "outside" and not outside.storm, "a sunny walk")
  T.wait(10)
  T.shot("village_day")
  outside.player.x, outside.player.z = 9, 13
  T.press("E")
  T.wait(2)
  T.expect(game.mode == "room", "back inside")
end
