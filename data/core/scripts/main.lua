-- Byte Storm entry point. The engine calls update(dt) at a fixed 60 Hz and draw() every frame.
local i18n = require("i18n")
local input = require("input")
local touch = require("touch")
local hud = require("hud")
local player = require("player")
local bedroom = require("world.bedroom")

local game = { room = bedroom }

local REACH = 1.6
local cube = bs.mesh_cube(0.5)

function game.start()
  i18n.set(i18n.detect(bs.locale()))
  local s = bedroom.spawn
  game.player = player.new(s.x, s.y, s.z, s.yaw)
  game.captured = false
  game.target = nil
end

local actions = {
  kite = function()
    hud.show(i18n.t("msg.kite_not_ready"))
    bs.tone({ wave = "square", freq = 880, dur = 0.06, vol = 0.3 })
    bs.tone({ wave = "square", freq = 1320, dur = 0.08, vol = 0.3 })
  end,
  books = function() hud.show(i18n.t("msg.books")) end,
  bed = function() hud.show(i18n.t("msg.bed")) end,
}

function game.update(dt)
  touch.update(input)
  if input.pressed("language") then
    i18n.set(i18n.next_language())
    hud.show(i18n.t("msg.language"))
  end
  if not touch.active then
    if input.pressed("release") then game.captured = false
    elseif bs.mouse_pressed(1) then game.captured = true end
  end
  bs.capture_mouse(game.captured)
  game.player:update(dt, input, bedroom.boxes)
  game.target = game.player:look_target(bedroom.boxes, REACH)
  if game.target and input.pressed("interact") then actions[game.target.interact]() end
  hud.update(dt)
  input.end_step()
end

function game.draw()
  local p = game.player
  local ex, ey, ez = p:eye()
  local f = p:forward()
  bs.clear(0.02, 0.02, 0.04)
  bs.camera(ex, ey, ez, ex + f.x, ey + f.y, ez + f.z, 70)
  bs.light(-0.6, -0.5, -0.3, 0.25, 0.3, 0.45, 0.08, 0.09, 0.13) -- moonlight through the window
  for _, l in ipairs(bedroom.lights) do
    bs.point_light(l.x, l.y, l.z, l.color[1], l.color[2], l.color[3], l.range)
  end
  for _, b in ipairs(bedroom.boxes) do
    local sx, sy, sz = b.max.x - b.min.x, b.max.y - b.min.y, b.max.z - b.min.z
    local c = b.color
    bs.draw(cube, b.min.x + sx / 2, b.min.y + sy / 2, b.min.z + sz / 2, 0, 0, sx, c[1], c[2], c[3], sy, sz)
  end
  local prompt = game.target and i18n.t(game.target.prompt, { key = input.key_label("interact") })
  local hint = not game.captured and not touch.active and bs.last_device() ~= "gamepad" and i18n.t("hud.click_to_look")
  hud.draw(prompt, hint or nil)
  touch.draw()
end

game.start()
return game
