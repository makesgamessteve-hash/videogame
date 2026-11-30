-- Byte Storm entry point. The engine calls update(dt) at a fixed 60 Hz and draw() every frame.
local i18n = require("i18n")
local input = require("input")
local touch = require("touch")
local hud = require("hud")
local player = require("player")
local bedroom = require("world.bedroom")
local sprite = require("lib.sprite")
local shapes = require("lib.shapes")
local kos = require("kite.os")

local game = { room = bedroom, clock = 21.5 }

local REACH = 1.6
local solids = bedroom.colliders()
local look_boxes = {}
for _, b in ipairs(solids) do look_boxes[#look_boxes + 1] = b end
for _, b in ipairs(bedroom.interactive) do table.insert(look_boxes, 1, b) end

local visuals = bedroom.build()
local cat_tex = assert(bs.texture("sprites/pixel_cat.png"))
local quad = shapes.sprite_quad()
local robot = assert(bs.vox_load("voxels/robot.vox"))
local robot_frames = { bs.vox_mesh(robot, 1), bs.vox_mesh(robot, 2) }
local robot_pal = bs.vox_palette(robot)
local screen_mesh = bedroom.screen_mesh()
kos.init()

function game.start()
  i18n.set(i18n.detect(bs.locale()))
  local s = bedroom.spawn
  game.player = player.new(s.x, s.y, s.z, s.yaw)
  game.captured = false
  game.target = nil
  game.mode = "room"
end

local actions = {
  kite = function()
    game.mode = "computer"
    game.captured = false
    kos.quit = false
    bs.tone({ wave = "square", freq = 880, dur = 0.06, vol = 0.3 })
    bs.tone({ wave = "square", freq = 1320, dur = 0.08, vol = 0.3 })
  end,
  books = function() hud.show(i18n.t("msg.books")) end,
  bed = function() hud.show(i18n.t("msg.bed")) end,
}

-- Flickering candle: deterministic wobble from the simulated time.
local function flicker(t)
  return 0.8 + 0.12 * math.sin(t * 13.1) + 0.08 * math.sin(t * 31.7 + 1.3)
end

function game.update(dt)
  touch.update(input)
  if input.pressed("language") then
    i18n.set(i18n.next_language())
    hud.show(i18n.t("msg.language"))
  end
  if game.mode == "computer" then
    local pad = { input.down("left"), input.down("right"), input.down("forward"), input.down("back"),
                  input.down("kite_a") or input.down("jump") or input.down("interact"), input.down("kite_b") }
    kos.update(dt, pad, touch.active)
    if kos.quit then game.mode = "room" end
    bs.capture_mouse(false)
    hud.update(dt)
    input.end_step()
    return
  end
  if not touch.active then
    if input.pressed("release") then game.captured = false
    elseif bs.mouse_pressed(1) then game.captured = true end
  end
  bs.capture_mouse(game.captured)
  if bs.key_pressed("F3") then game.clock = (game.clock + 3) % 24 end
  game.player:update(dt, input, solids)
  game.target = game.player:look_target(look_boxes, REACH)
  local c = bedroom.candle
  if bs.frames() % 3 == 0 then bs.emit("fire", c.x, c.y + 0.02, c.z, 1, 0.006) end
  if bs.frames() % 20 == 0 then bs.emit("smoke", c.x, c.y + 0.12, c.z, 1, 0.01) end
  if game.target and input.pressed("interact") then actions[game.target.interact]() end
  hud.update(dt)
  input.end_step()
end

function game.draw()
  local p = game.player
  local ex, ey, ez = p:eye()
  local f = p:forward()
  local t = bs.time()
  bs.sky(game.clock, 0)
  bs.fog(0.02, 2.5)
  bs.render_settings({ shadow_radius = 5 })
  bs.camera(ex, ey, ez, ex + f.x, ey + f.y, ez + f.z, 70)
  for i, l in ipairs(bedroom.lights) do
    local k = l.flicker and flicker(t) or 1
    bs.point_light(l.x, l.y, l.z, l.color[1] * k, l.color[2] * k, l.color[3] * k, l.range)
    if l.shadow then bs.shadow_light(i) end
  end
  for _, v in ipairs(visuals) do bs.draw(v.mesh, v.opts) end
  local cat = bedroom.cat
  bs.draw(quad, { x = cat.x, y = cat.y, z = cat.z, scale = cat.size, tex = cat_tex, billboard = true,
                  alpha_test = true, uv = sprite.frame_uv(sprite.frame_at({ frames = 4, fps = 4 }, t), 4, 1) })
  local r = bedroom.robot
  bs.draw(robot_frames[math.floor(t * 2) % 2 + 1], { x = r.x, y = r.y, z = r.z, scale = r.scale,
                                                    yaw = math.pi / 2, tex = robot_pal, rough = 0.4 })
  bs.draw(screen_mesh, { tex = kos.draw(), unlit = true, emissive = 0.2, no_shadow = true })
  if game.mode == "computer" then
    bs.image(kos.screen, 0, 0, kos.W, kos.H)
    if kos.view == "run" then touch.draw() end
    return
  end
  local prompt = game.target and i18n.t(game.target.prompt, { key = input.key_label("interact") })
  local hint = not game.captured and not touch.active and bs.last_device() ~= "gamepad" and i18n.t("hud.click_to_look")
  hud.draw(prompt, hint or nil)
  touch.draw()
end

game.start()
return game
