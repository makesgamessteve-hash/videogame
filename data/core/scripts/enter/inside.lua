-- Inside a game: the cart keeps running on its KITE-16 while you play it in first person.
-- You steer the cart's player with first-person controls; the Patch Wand is the A button.
local world3d = require("enter.world3d")
local backpack = require("enter.backpack")
local cart = require("kite.cart")
local shapes = require("lib.shapes")
local util = require("lib.util")
local i18n = require("i18n")
local ui = require("kite.ui")

local inside = { EYE = 1.0 }
local quad = shapes.sprite_quad()
local cube = bs.mesh_cube(0.5)
local cat_tex

-- start_level: a level number to begin with (the level editor's "peek in 3D"), default 0
function inside.start(c, machine, code, start_level)
  inside.cart, inside.m = c, machine
  inside.voxels = {}
  if c.sheet then c.sprites = bs.png_encode(c.sheet) end
  inside.sheet = c.sprites and bs.png_decode(c.sprites) or bs.texture_new(128, 64)
  local ok, err, line = cart.boot(machine, c, code)
  inside.done, inside.result, inside.error = false, nil, nil
  if not ok then
    inside.done, inside.result, inside.error = true, "error", { err, line }
    return false
  end
  if start_level then machine:set_global("_start_level", start_level) end
  local b = backpack.bonus()
  machine:set_global("_bonus_hp", b.hp)
  machine:set_global("_bonus_speed", b.speed)
  machine:set_global("_bonus_power", b.power)
  for _, k in ipairs({ "_move_x", "_move_y", "_face_x", "_face_y" }) do machine:set_global(k, 0) end
  inside.yaw, inside.pitch = math.pi, 0  -- look "down" the level (+y in the cart = +z in the world)
  inside.level_key, inside.world = nil, nil
  inside.flash, inside.won_time, inside.idle, inside.hint = 0, nil, 0, nil
  inside.pet = nil
  inside.hp_prev = nil
  inside.wand_time = 0
  cat_tex = cat_tex or bs.texture("sprites/pixel_cat.png")
  for _ = 1, 3 do -- the cart's main code runs first, then the kit starts the level
    machine:frame({})
    inside.read()
    if inside.player then break end
  end
  return true
end

function inside.read()
  local m = inside.m
  inside.player, inside.game, inside.things = m:global("player"), m:global("game") or {}, m:global("things") or {}
end

local function rebuild_if_needed()
  local g = inside.game
  local key = tostring(g.level_number) .. ":" .. tostring(g.level and #g.level)
  if key ~= inside.level_key and g.level then
    inside.level_key = key
    inside.world = world3d.build(inside.cart, g.level, inside.sheet)
  end
end

local function finish(result)
  inside.done, inside.result = true, result
  inside.collected = backpack.add(inside.game.collected, inside.cart.id)
end

-- Where the companion points: nearest loot, else the boss, else the exit.
function inside.hint_target()
  local p, best, kind = inside.player, nil, nil
  local boss_alive = false
  for _, t in pairs(inside.things) do
    if t.alive and t.kind == "boss" then boss_alive = true end
  end
  for _, t in pairs(inside.things) do
    if t.alive and t ~= p and (t.kind == "loot" or t.kind == "upgrade" or (t.kind == "boss" and boss_alive)) then
      local d = math.abs(t.x - p.x) + math.abs(t.y - p.y)
      if not best or d < best[3] then best, kind = { t.x, t.y, d }, t.kind end
    end
  end
  if not best and inside.world and inside.world.exits[1] then
    local e = inside.world.exits[1]
    return e.x, e.z, "exit"
  end
  if best then
    local x, z = world3d.to_world(best[1], best[2])
    return x, z, kind
  end
end

function inside.update(dt, input)
  if inside.done then return end
  local lx, ly = input.look(dt)
  inside.yaw = inside.yaw + lx
  inside.pitch = util.clamp(inside.pitch + ly, -1.2, 1.2)
  local mx, my = input.move()
  local s, c = math.sin(inside.yaw), math.cos(inside.yaw)
  local wx, wz = s * my + c * mx, -c * my + s * mx
  local m = inside.m
  m:set_global("_move_x", wx)
  m:set_global("_move_y", wz)
  m:set_global("_face_x", s)
  m:set_global("_face_y", -c)
  local attack = input.pressed("interact") or input.pressed("kite_a") or input.pressed("jump")
  if attack then
    inside.wand_time = 0.25
    bs.tone({ wave = "triangle", freq = 1200, dur = 0.08, slide = -2400, vol = 0.25 })
  end
  m:frame({ false, false, false, false, attack, false })
  inside.wand_time = math.max(0, inside.wand_time - dt)
  inside.read()
  local st, err, line = m:status()
  if st == "error" then inside.error = { err, line }; return finish("error") end
  local p = inside.player
  if not p then return finish("error") end
  rebuild_if_needed()
  if inside.hp_prev and p.hp < inside.hp_prev then inside.flash = 0.35 end
  inside.hp_prev = p.hp
  inside.flash = math.max(0, inside.flash - dt)
  -- the companion trots after you
  local px, pz = world3d.to_world(p.x, p.y)
  inside.pet = inside.pet or { x = px, z = pz }
  inside.pet.x = inside.pet.x + (px - math.sin(inside.yaw) * 0.8 - inside.pet.x) * math.min(1, dt * 3)
  inside.pet.z = inside.pet.z + (pz + math.cos(inside.yaw) * 0.8 - inside.pet.z) * math.min(1, dt * 3)
  inside.idle = (math.abs(mx) + math.abs(my) < 0.01) and inside.idle + dt or 0
  if inside.idle > 6 then
    inside.idle = 0
    local tx, tz, kind = inside.hint_target()
    if tx then inside.hint = { kind = kind, time = 4, x = tx, z = tz } end
  end
  if inside.hint then
    inside.hint.time = inside.hint.time - dt
    if inside.hint.time <= 0 then inside.hint = nil end
  end
  if inside.game.won then
    inside.won_time = (inside.won_time or 0) + dt
    if inside.won_time > 3 then return finish("won") end
  end
  if input.pressed("release") then return finish("left") end
end

local function sprite_frame(t)
  local anims = inside.cart.info.anims or {}
  local a = t.anim and anims[t.anim]
  if not a or #a.frames == 0 then return t.sprite or 0 end
  return a.frames[math.floor(bs.time() * (a.fps or 4)) % #a.frames + 1]
end

-- The voxel model of a thing whose cart.json entry says "voxel": "name" (cached per cart).
function inside.voxel_of(t)
  local info = inside.cart.info.things and inside.cart.info.things[t.code]
  local name = info and info.voxel
  if not name then return nil end
  inside.voxels = inside.voxels or {}
  if inside.voxels[name] == nil then
    local bytes = inside.cart.voxel_files and inside.cart.voxel_files[name]
    local v = bytes and bs.vox_parse(bytes)
    if v then
      local n, sx, sy, sz = bs.vox_frames(v)
      local entry = { frames = {}, pal = bs.vox_palette(v), size = math.max(sx, sy, sz) }
      for f = 1, n do entry.frames[f] = bs.vox_mesh(v, f) end
      inside.voxels[name] = entry
    else
      inside.voxels[name] = false
    end
  end
  return inside.voxels[name] or nil
end

function inside.draw()
  local p, w = inside.player, inside.world
  if not p or not w then return end
  local px, pz = world3d.to_world(p.x, p.y)
  local fx, fy, fz = math.sin(inside.yaw) * math.cos(inside.pitch), -math.sin(inside.pitch), -math.cos(inside.yaw) * math.cos(inside.pitch)
  local night = inside.cart.info.sky == "night"
  bs.sky(night and 22 or 16.5, 0)
  local bg = ui.palette[(inside.game.background or 1) + 1]
  bs.fog(night and 0.08 or 0.02, 3)
  bs.clear((bg >> 16) / 255, (bg >> 8 & 255) / 255, (bg & 255) / 255)
  bs.render_settings({ shadow_radius = 12, exposure = 0.8 })
  bs.camera(px, inside.EYE, pz, px + fx, inside.EYE + fy, pz + fz, 75)
  bs.xr_origin(px, 0, pz, inside.yaw)
  local _, h = bs.texture_size(inside.sheet)
  local rows = math.max(1, h // 16)
  bs.draw(w.mesh, { tex = inside.sheet, rough = 0.85 })
  -- the nearest lights only (the renderer has eight)
  table.sort(w.lights, function(a, b) return (a.x - px) ^ 2 + (a.z - pz) ^ 2 < (b.x - px) ^ 2 + (b.z - pz) ^ 2 end)
  for i = 1, math.min(5, #w.lights) do
    local l = w.lights[i]
    bs.point_light(l.x, l.y, l.z, 1.6, 1.1, 0.6, 5)
    if i == 1 then bs.shadow_light(1) end
  end
  for _, e in ipairs(w.exits) do
    bs.point_light(e.x, 0.6, e.z, 0.4, 1.0, 1.4, 3)
    if bs.frames() % 6 == 0 then bs.emit("magic", e.x, 0.1, e.z, 1, 0.4) end
  end
  for i = 1, math.min(8, #w.water) do
    local r = w.water[i]
    bs.water(r[1], r[2], r[3], r[4], -0.05)
  end
  for _, t in pairs(inside.things) do
    if t.alive and t.kind ~= "player" and (t.hurt_timer or 0) // 4 % 2 == 0 then
      local x, z = world3d.to_world(t.x, t.y)
      local size = t.kind == "boss" and world3d.S * 1.6 or world3d.S * 0.9
      local vox = inside.voxel_of(t)
      if vox then -- a voxel model stands on the floor and faces where it walks
        local frame = vox.frames[math.floor(bs.time() * 4) % #vox.frames + 1]
        bs.draw(frame, { x = x, y = 0, z = z, scale = size / vox.size, yaw = math.atan(t.dir_x or 0, t.dir_y or 1),
                         tex = vox.pal, emissive = t.kind == "loot" and 0.4 or 0 })
      else
        bs.draw(quad, { x = x, y = 0, z = z, scale = size, tex = inside.sheet, billboard = true, alpha_test = true,
                        uv = world3d.cell_uv(sprite_frame(t), rows), emissive = t.kind == "loot" and 0.6 or 0 })
      end
    end
  end
  if inside.pet and cat_tex then
    bs.draw(quad, { x = inside.pet.x, y = 0, z = inside.pet.z, scale = 0.5, tex = cat_tex, billboard = true, alpha_test = true,
                    uv = { (math.floor(bs.time() * 4) % 4) / 4, 0, (math.floor(bs.time() * 4) % 4 + 1) / 4, 1 } })
  end
  if inside.wand_time > 0 then
    bs.emit("magic", px + fx * 0.6, inside.EYE - 0.25, pz + fz * 0.6, 3, 0.05)
  end
  -- the Patch Wand in your hand
  local rx, rz = math.cos(inside.yaw), math.sin(inside.yaw)
  bs.draw(cube, { x = px + fx * 0.45 + rx * 0.18, y = inside.EYE - 0.3, z = pz + fz * 0.45 + rz * 0.18, yaw = -inside.yaw,
                  pitch = 0.5, sx = 0.025, sy = 0.25, sz = 0.025, color = { 0.6, 0.9, 1.0 }, emissive = 1.5 + inside.wand_time * 8,
                  no_shadow = true })
  inside.draw_hud()
end

function inside.draw_hud()
  local sw, sh = bs.screen_size()
  local p, g = inside.player, inside.game
  for i = 1, p.max_hp or 0 do
    bs.rect(6 + (i - 1) * 12, 6, 9, 9, i <= p.hp and 0xFF004DFF or 0x5F574FFF)
  end
  local score = tostring(g.score or 0)
  bs.text(score, sw - bs.text_width(score) - 6, 6, 0xFFEC27FF)
  bs.rect(sw / 2 - 1, sh / 2 - 1, 2, 2, 0xFFFFFFFF)
  if (g.message_timer or 0) > 0 and g.message then
    local mw = bs.text_width(g.message)
    bs.rect((sw - mw) / 2 - 3, sh - 42, mw + 6, 12, 0x000000A0)
    bs.text(g.message, (sw - mw) / 2, sh - 40, 0xFFF1E8FF)
  end
  if inside.hint then
    local text = i18n.t("enter.hint_" .. inside.hint.kind)
    bs.text(text, (sw - bs.text_width(text)) / 2, 22, 0xFFA300FF)
  end
  if inside.flash > 0 then bs.rect(0, 0, sw, sh, 0xFF000000 | math.floor(inside.flash * 300 * require("settings").flash())) end
end

return inside
