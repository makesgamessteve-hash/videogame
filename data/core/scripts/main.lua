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
local reader = require("books.reader")
local night = require("net.night")
local progress = require("progress")
local cart = require("kite.cart")
local inside = require("enter.inside")
local story = require("story")
local outside = require("storm.outside")
local settings = require("settings")

local game = { room = bedroom, clock = 21.5 }

local REACH = 1.6
local solids = bedroom.colliders()
local look_boxes = {}
for _, b in ipairs(solids) do look_boxes[#look_boxes + 1] = b end
for _, b in ipairs(bedroom.interactive) do table.insert(look_boxes, 1, b) end

local visuals = bedroom.build()
local cat_tex = assert(bs.texture("sprites/pixel_cat.png"))
local quad = shapes.sprite_quad()
local cube = bs.mesh_cube(0.5)
local robot = assert(bs.vox_load("voxels/robot.vox"))
local robot_frames = { bs.vox_mesh(robot, 1), bs.vox_mesh(robot, 2) }
local robot_pal = bs.vox_palette(robot)
local screen_mesh = bedroom.screen_mesh()
kos.init()

function game.start()
  local lang = settings.get("language")
  i18n.set(lang == "auto" and i18n.detect(bs.locale()) or lang)
  settings.apply()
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
  books = function()
    game.mode = "book"
    game.captured = false
    reader.open(i18n.lang())
    story.event("read_book")
  end,
  door = function()
    game.go_outside()
  end,
  bed = function()
    if game.storm_pending then
      hud.show(i18n.t("story.storm"), 4)
      return
    end
    local t = story.tonight()
    local kind = t and t.kind
    if kind == "storm" then game.storm(t.district)
    elseif kind == "lightning" or kind == "sample" or kind == "own" or kind == "finale" then
      game.mode, game.lightning_time, game.dream = "lightning", 0, kind
      bs.tone({ wave = "noise", freq = 70, dur = 1.6, vol = 0.6, a = 0.01, d = 0.6, s = 0.5, r = 1.2 })
    elseif kind == "festival" then game.mode, game.festival_time = "festival", 0
    else game.start_sleep() end
  end,
}

game.actions = actions

-- A storm night: the sky turns colourful and the glitchlings wait in `district`.
function game.storm(district)
  game.storm_pending = district
  game.clock = 23
  bs.tone({ wave = "noise", freq = 70, dur = 1.6, vol = 0.6, a = 0.01, d = 0.6, s = 0.5, r = 1.2 })
  hud.show(i18n.t(district == "square" and "story.finale_storm" or "story.storm"), 6)
end

-- The game a dream night pulls you into.
function game.dream_cart(kind)
  if kind == "sample" then return assert(cart.read("dungeon_dash", "sample")) end
  local ready = kos.cart and kos.cart.info.levels and #cart.checklist(kos.cart) == 0 and kos.cart
  if kind == "lightning" then return ready or assert(cart.read("garden_blocks", "sample")), ready and kos.editor and kos.editor:text() end
  -- shortcut: the finale plays your newest published game, not a mix of all of them; stitch levels once carts share tiles
  local pub = progress.get().published
  local newest = pub[#pub] and cart.read(pub[#pub].id, pub[#pub].source)
  return newest or ready or assert(cart.read("pixel_garden", "sample"))
end

function game.go_outside()
  outside.start(game.storm_pending ~= nil, story.storm_level(), game.storm_pending)
  game.mode = "outside"
  game.captured = true
end

function game.come_back()
  game.mode = "room"
  local s = bedroom.spawn
  game.player.x, game.player.z, game.player.yaw = 0.95, 3.0, math.pi
  if outside.result == "won" then
    game.story_saved = "story.saved_" .. outside.district
    game.storm_pending = nil
    story.after_storm(outside.district)
    game.start_sleep()
  end
end

function game.start_sleep()
  game.mode = "sleep"
  game.sleep_time = 0
  night.start()
end

-- Step into a cart: `after` is where you return ("computer" or "sleep").
function game.enter(c, code, after, start_level)
  game.after_inside = after
  if inside.start(c, kos.machine, code, start_level) then
    game.mode = "inside"
    game.captured = true
  else
    game.leave_inside()
  end
end

function game.leave_inside()
  local r = inside.result
  local msg = r == "won" and i18n.t("enter.won") or r == "error" and inside.error and
              i18n.t("enter.error", { line = inside.error[2] or 0, msg = inside.error[1] }) or i18n.t("enter.left")
  if (inside.collected or 0) > 0 then msg = msg .. " " .. i18n.t("enter.backpack", { n = inside.collected }) end
  hud.show(msg, 5)
  inside.collected = 0
  if r == "won" then story.event("won_game") end
  local after = game.after_inside
  if after == "lightning" then
    story.after_lightning()
    game.story_morning = true
    game.start_sleep()
  elseif after == "finale" then -- you wake up in your room: the Big Glitch is on the square!
    game.mode = "room"
    game.storm("square")
  elseif after == "sample" or after == "own" then
    story.night_done()
    game.story_morning = "story.woke_" .. after
    game.start_sleep()
  else
    game.mode = "computer"
    kos.quit = false
  end
end

-- Posters of published games: the boss sprite of each cart, framed on the wall.
local posters = {}
local function poster_for(entry)
  if posters[entry.id] ~= nil then return posters[entry.id] end
  local c = cart.read(entry.id, entry.source)
  local tex = c and c.sprites and bs.png_decode(c.sprites)
  local boss
  for _, t in pairs(c and c.info.things or {}) do if t.type == "boss" then boss = t.sprite end end
  if tex and boss then
    local _, h = bs.texture_size(tex)
    local rows = h // 16
    posters[entry.id] = { tex = tex, uv = { (boss % 8) / 8, (boss // 8) / rows, (boss % 8 + 1) / 8, (boss // 8 + 1) / rows } }
  else
    posters[entry.id] = false
  end
  return posters[entry.id]
end

local function draw_decor(t)
  if progress.owns("decor_lamp") then
    local k = 0.6 + 0.4 * math.sin(t * 0.7)
    bs.point_light(3.85, 0.95, 0.4, 1.2 * k, 0.3, 1.0 * (1 - k) + 0.3, 2.0)
    bs.draw(cube, { x = 3.85, y = 0.62, z = 0.4, sx = 0.12, sy = 0.3, sz = 0.12, color = { 0.9, 0.3 + 0.4 * k, 0.6 }, emissive = 2 })
  end
  if progress.owns("decor_lights") then
    local colors = { { 1, 0.4, 0.4 }, { 0.4, 1, 0.5 }, { 0.5, 0.6, 1 } }
    for i, c in ipairs(colors) do
      local x = 0.6 + i * 0.9
      bs.point_light(x, 2.5, 3.4, c[1] * 0.6, c[2] * 0.6, c[3] * 0.6, 1.5)
      bs.draw(cube, { x = x, y = 2.5, z = 3.45, scale = 0.05, color = { c[1], c[2], c[3] }, unlit = true, emissive = 3 })
    end
  end
  if progress.owns("decor_plant") then
    bs.draw(cube, { x = 3.7, y = 0.15, z = 1.2, sx = 0.25, sy = 0.3, sz = 0.25, color = { 0.6, 0.35, 0.2 } })
    bs.draw(cube, { x = 3.7, y = 0.55, z = 1.2, sx = 0.4, sy = 0.5, sz = 0.4, color = { 0.2, 0.6, 0.25 }, rough = 0.9 })
  end
  for i, entry in ipairs(progress.get().published) do
    if i > 3 then break end
    local pst = poster_for(entry)
    if pst then
      bs.draw(quad, { x = 2.95 + (i - 1) * 0.36, y = 1.55, z = 0.02, sx = 0.3, sy = 0.3, sz = 1, tex = pst.tex, uv = pst.uv,
                      alpha_test = true, no_shadow = true })
    end
  end
end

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
  if game.mode == "book" then
    reader.update(kos.pointer())
    if reader.try then
      kos.load_playground(reader.try.text, reader.try.lang)
      reader.try = nil
      game.mode = "computer"
      kos.quit = false
    elseif reader.closed then
      game.mode = "room"
    end
    bs.capture_mouse(false)
    input.end_step()
    return
  end
  if game.mode == "sleep" then
    game.sleep_time = game.sleep_time + dt
    local done = night.step(60)
    if done and game.sleep_time > 1.5 then
      local reviews = night.finish()
      game.clock = 8
      game.mode = "room"
      local d = progress.get()
      hud.show(reviews > 0 and i18n.t("sleep.morning", { day = d.day, reviews = reviews }) or i18n.t("sleep.quiet", { day = d.day }), 5)
      if game.story_morning then hud.show(i18n.t(game.story_morning == true and "story.woke" or game.story_morning), 6) end
      if game.story_saved then hud.show(i18n.t(game.story_saved), 8) end
      game.story_morning, game.story_saved = nil, nil
    end
    input.end_step()
    return
  end
  if game.mode == "lightning" then
    game.lightning_time = game.lightning_time + dt
    if game.lightning_time > 3 then
      local c, code = game.dream_cart(game.dream)
      game.enter(c, code, game.dream)
    end
    input.end_step()
    return
  end
  if game.mode == "festival" then
    game.festival_time = game.festival_time + dt
    if game.festival_time > 40 or (game.festival_time > 2 and input.pressed("interact")) then
      story.finish()
      game.start_sleep()
    end
    input.end_step()
    return
  end
  if game.mode == "outside" then
    bs.capture_mouse(not touch.active)
    outside.update(dt, input)
    if outside.done then game.come_back() end
    hud.update(dt)
    input.end_step()
    return
  end
  if game.mode == "inside" then
    bs.capture_mouse(not touch.active)
    inside.update(dt, input)
    if inside.done then game.leave_inside() end
    hud.update(dt)
    input.end_step()
    return
  end
  if game.mode == "computer" then
    -- on the KITE-32 the mouse is its own device, so a click is not also the A button
    local k32 = kos.cart and cart.model(kos.cart) == 32
    local pad = { input.down("left"), input.down("right"), input.down("forward"), input.down("back"),
                  input.down("kite_a") or input.down("jump") or (not k32 and input.down("interact")), input.down("kite_b"),
                  input.down("kite_c"), input.down("kite_d"), input.down("kite_start") }
    kos.update(dt, pad, touch.active)
    if kos.quit then game.mode = "room" end
    if kos.peek_level then -- the level editor's "3D": walk through that level right away
      local n = kos.peek_level
      kos.peek_level = nil
      game.enter(kos.cart, kos.editor and kos.editor:text(), "computer", n)
    end
    if kos.storm_request then -- the Storm Machine: replay any district's night
      game.mode = "room"
      game.storm(kos.storm_request)
      kos.storm_request = nil
    end
    if kos.enter_requested then
      kos.enter_requested = false
      game.enter(kos.cart, kos.editor and kos.editor:text(), "computer")
    end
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
  local mx, my = input.move()
  bs.render_settings({ comfort = bs.xr_active() and settings.get("vignette") and (mx ~= 0 or my ~= 0) and 0.8 or 0 })
  if game.mode == "outside" then
    outside.draw()
    touch.draw(not outside.at_door and "touch.wand" or nil)
    return
  end
  if game.mode == "inside" then
    inside.draw()
    hud.draw(nil, nil)
    touch.draw("touch.wand")
    return
  end
  local p = game.player
  local ex, ey, ez = p:eye()
  local f = p:forward()
  local t = bs.time()
  bs.sky(game.clock, game.storm_pending and 1 or 0)
  if game.storm_pending then
    local f = math.max(0, math.sin(t * 2.3) * math.sin(t * 5.1)) ^ 4 * settings.flash()
    local hue = math.floor(t / 2) % 3
    bs.light(-0.6, -0.5, -0.3, 0.2 + f * (hue == 0 and 3 or 0.5), 0.2 + f * (hue == 1 and 3 or 0.5), 0.3 + f * (hue == 2 and 3 or 1),
             0.06, 0.06, 0.1)
  end
  bs.fog(0.02, 2.5)
  bs.render_settings({ shadow_radius = 5 })
  bs.camera(ex, ey, ez, ex + f.x, ey + f.y, ez + f.z, 70)
  bs.xr_origin(game.player.x, game.player.y, game.player.z, game.player.yaw)
  for i, l in ipairs(bedroom.lights) do
    local k = l.flicker and flicker(t) or 1
    bs.point_light(l.x, l.y, l.z, l.color[1] * k, l.color[2] * k, l.color[3] * k, l.range)
    if l.shadow then bs.shadow_light(i) end
  end
  for _, v in ipairs(visuals) do bs.draw(v.mesh, v.opts) end
  local cat = bedroom.cat
  bs.draw(quad, { x = cat.x, y = cat.y, z = cat.z, scale = cat.size, tex = cat_tex, billboard = true,
                  alpha_test = true, uv = sprite.frame_uv(sprite.frame_at({ frames = 4, fps = 4 }, t), 4, 1) })
  draw_decor(t)
  local r = bedroom.robot
  bs.draw(robot_frames[math.floor(t * 2) % 2 + 1], { x = r.x, y = r.y, z = r.z, scale = r.scale,
                                                    yaw = math.pi / 2, tex = robot_pal, rough = 0.4 })
  bs.draw(screen_mesh, { tex = kos.draw(), unlit = true, emissive = 0.2, no_shadow = true })
  if game.mode == "computer" then
    bs.image(kos.screen, 0, 0, kos.W, kos.H)
    if kos.view == "run" then touch.draw() end
    return
  end
  if game.mode == "book" then
    bs.image(reader.draw(), 0, 0, reader.W, reader.H)
    return
  end
  if game.mode == "lightning" then
    local w, h = bs.screen_size()
    local t = game.lightning_time
    local flash = (t < 0.15 or (t > 0.5 and t < 0.6) or t > 2.4) and math.floor(230 * settings.flash()) or 0
    bs.rect(0, 0, w, h, 0xE0E8FF00 | flash)
    hud.lines(i18n.t(t >= 1.5 and "story.pulled" or game.dream == "lightning" and "story.lightning" or "story.dream_" .. game.dream), h - 50)
    return
  end
  if game.mode == "festival" then
    game.draw_festival()
    return
  end
  if game.mode == "sleep" then
    local w, h = bs.screen_size()
    local fade = math.min(1, game.sleep_time / 0.8)
    bs.rect(0, 0, w, h, math.floor(fade * 255) | 0x05050A00)
    local text = i18n.t("sleep.night", { day = progress.get().day })
    bs.text(text, (w - bs.text_width(text)) / 2, h / 2 - 10, 0xC2C3C7FF)
    bs.rect(w / 2 - 80, h / 2 + 6, math.floor(160 * night.progress()), 4, 0x29ADFFFF)
    return
  end
  local prompt = game.target and i18n.t(game.target.prompt, { key = input.key_label("interact") })
  local hint = not game.captured and not touch.active and bs.last_device() ~= "gamepad" and i18n.t("hud.click_to_look")
  hud.draw(prompt, hint or nil)
  touch.draw()
end

-- The festival on the square: fireworks, and the credits roll with everyone's games in them.
function game.festival_lines()
  local lines = { i18n.t("festival.title"), "", i18n.t("festival.games") }
  for _, p in ipairs(progress.get().published) do lines[#lines + 1] = p.title end
  for i = 1, 8 do lines[#lines + 1] = "" ; lines[#lines + 1] = i18n.t("credits." .. i) end
  return lines
end

function game.draw_festival()
  local w, h = bs.screen_size()
  local t = game.festival_time
  bs.rect(0, 0, w, h, 0x0B0B22FF)
  for i = 0, 5 do -- fireworks: rings of sparks, each with its own rhythm
    local age = (t * 0.6 + i * 0.37) % 1.6
    local cx, cy = (i * 97 + 40) % w, 30 + (i * 53) % (h // 2)
    for k = 0, 11 do
      local a = k / 12 * math.pi * 2
      local col = ({ 0xFF004DFF, 0xFFA300FF, 0xFFEC27FF, 0x00E436FF, 0x29ADFFFF, 0xFF77A8FF })[i + 1]
      bs.rect(cx + math.cos(a) * age * 40, cy + math.sin(a) * age * 40, 2, 2, col)
    end
  end
  for i, line in ipairs(game.festival_lines()) do
    local y = h - t * 18 + (i - 1) * 12
    if y > -10 and y < h then bs.text(line, (w - bs.text_width(line)) / 2, y, i == 1 and 0xFFEC27FF or 0xFFF1E8FF) end
  end
end

-- Little notes when a task, challenge or trophy is done (in the room and on the KITE screen).
function story.on_new(list)
  local parts = {}
  for _, n in ipairs(list) do
    parts[#parts + 1] = i18n.t("toast." .. n.kind, { name = i18n.t(n.kind .. "." .. n.id), coins = n.coins })
  end
  local text = table.concat(parts, "  ")
  hud.show(text, 5)
  kos.notify(text)
end

game.start()
return game
