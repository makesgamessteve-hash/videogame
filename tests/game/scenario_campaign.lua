-- The whole campaign in fast forward: the day-4 boot fix, the neighbours, a park storm with its
-- glowing tiles, the finale against the Big Glitch on the square, the festival and New Game+.
local T = require("lib")

local function fight(game, outside, glitch)
  local frames = 0
  while game.mode == "outside" and frames < 9000 do
    local p = outside.player
    local target
    for _, g in ipairs(glitch.list) do if g.alive then target = g; break end end
    if target then
      p.x, p.z, p.yaw = target.x + 1.0, target.z, -math.pi / 2
      bs.inject_key("Space", true)
      T.wait(1)
      bs.inject_key("Space", false)
      T.wait(18)
      frames = frames + 19
    else
      T.wait(10)
      frames = frames + 10
    end
  end
end

local function sleep_until_morning(game)
  local waited = 0
  while game.mode ~= "room" and waited < 3000 do T.wait(10); waited = waited + 10 end
end

local function at_bed(game)
  game.mode = "room"
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 2.6, 2.5, math.pi / 2, 0.7
  T.wait(2)
  T.press("E")
end

local function at_door(game)
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 0.95, 2.8, math.pi, 0.1
  T.wait(2)
  T.press("E")
end

return function()
  local game = require("main")
  local outside = require("storm.outside")
  local glitch = require("storm.glitchlings")
  local village = require("world.village")
  local progress = require("progress")
  local story = require("story")
  local kos = require("kite.os")
  local cart = require("kite.cart")
  require("i18n").set("en")
  progress.reset()
  story.after_lightning()

  -- Day 4: Grandma's boot screen hangs; add FRAME to the idle loop.
  progress.get().day = 4
  local c = assert(cart.read("kite_boot", "sample"))
  kos.cart, kos.editor = c, require("kite.editor").new(c.code:gsub("idle:   JMP idle", "idle:   FRAME\n        JMP idle"), "asm")
  game.mode = "computer"
  kos.run()
  T.wait(250)
  T.expect(story.state().events.boot_fixed, "the boot screen runs")
  T.shot("campaign_boot")
  kos.open_app("messages")
  T.wait(2)
  T.shot("campaign_messages")
  T.expect(story.tasks()[2].done, "the task is ticked off")
  game.mode = "room"

  -- The village by day: districts and neighbours.
  at_door(game)
  T.expect(game.mode == "outside", "outside")
  local function look(x, z, tx, tz) -- yaw 0 looks north (-z)
    outside.player.x, outside.player.z, outside.player.yaw, outside.player.pitch = x, z, math.atan(tx - x, z - tz), 0.05
  end
  look(32, 33, 32, 48)
  T.wait(3)
  T.shot("campaign_river_bridge")
  look(47, 34, 56, 22)
  T.wait(3)
  T.shot("campaign_square_tower")
  local mo = village.npcs[1]
  look(mo.x - 1.5, mo.z + 0.5, mo.x, mo.z)
  T.wait(2)
  T.press("E")
  T.expect(outside.message and outside.message:find("Mo", 1, true), "Mo talks")
  T.shot("campaign_mo")
  outside.done, outside.result = true, "home"
  T.wait(2)

  -- Day 5: the park storm.
  progress.get().day = 5
  at_bed(game)
  T.expect(game.storm_pending == "park", "the storm is in the park")
  at_door(game)
  T.expect(outside.district == "park", "in the park")
  T.wait(60)
  T.shot("campaign_park_storm")
  fight(game, outside, glitch)
  T.expect(story.state().events["storm_won:park"], "the park is safe")
  sleep_until_morning(game)

  -- Day 8: the finale. Your newest game first, then the Big Glitch on the square.
  require("net.night").publish(assert(cart.read("dungeon_dash", "sample")))
  progress.get().day = 8
  at_bed(game)
  T.expect(game.mode == "lightning" and game.dream == "finale", "the finale dream")
  T.wait(200)
  T.expect(game.mode == "inside", "inside your game")
  bs.inject_key("Escape", true)
  T.wait(2)
  bs.inject_key("Escape", false)
  local waited = 0
  while game.mode == "inside" and waited < 600 do T.wait(10); waited = waited + 10 end
  T.expect(game.storm_pending == "square", "the Big Glitch waits on the square")
  at_door(game)
  T.expect(outside.district == "square", "on the square")
  outside.next = #outside.plan.waves + 1 -- straight to the boss
  T.wait(30)
  T.expect(outside.boss and outside.boss.design.name == "The Big Glitch", "the Big Glitch")
  local b = outside.boss
  look(b.x - 2, b.z + 9, b.x, b.z)
  T.wait(2)
  T.shot("campaign_big_glitch")
  fight(game, outside, glitch)
  T.expect(story.state().achievements.big_glitch, "Willowbrook is saved")
  sleep_until_morning(game)

  -- Day 9: the festival, then New Game+.
  T.expect(progress.get().day == 9, "festival day")
  at_bed(game)
  T.expect(game.mode == "festival", "the festival")
  T.wait(240)
  T.shot("campaign_festival")
  T.press("E")
  sleep_until_morning(game)
  T.expect(story.finished() and progress.get().day == 10, "the story is finished")
  story.new_game_plus()
  T.expect(story.lightning_tonight() and story.state().achievements.festival, "New Game+ keeps the trophies")
end
