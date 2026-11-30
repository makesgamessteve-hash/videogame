-- Outside in the village: a peaceful walk by day, or the storm night with Glitchlings and a boss.
local village = require("world.village")
local player = require("player")
local weather = require("storm.weather")
local director = require("storm.director")
local glitch = require("storm.glitchlings")
local backpack = require("enter.backpack")
local shapes = require("lib.shapes")
local i18n = require("i18n")
local settings = require("settings")

local outside = { REACH = 3.2 }
local quad = shapes.sprite_quad()
local cube = bs.mesh_cube(0.5)

-- district: which part of Willowbrook the storm hits ("street", "park", "river", "tower", "square").
function outside.start(storm, level, district)
  outside.world = outside.world or village.build()
  outside.colliders = outside.colliders or village.colliders()
  outside.district = village.districts[district] and district or "street"
  local dd = village.districts[outside.district]
  outside.rifts = dd.rifts
  local s = village.spawn
  outside.home = storm and dd.start or s
  outside.player = player.new(outside.home.x, s.y, outside.home.z, s.yaw)
  outside.water, outside.hot = 0.05, 0
  outside.max_hp = 5 + backpack.bonus().hp + (settings.get("relaxed") and 3 or 0)
  outside.hp = outside.max_hp
  outside.storm, outside.done, outside.result = storm, false, nil
  outside.flash, outside.wand, outside.wand_cd, outside.message, outside.message_time = 0, 0, 0, nil, 0
  outside.won_time, outside.boss = nil, nil
  glitch.reset()
  if storm then
    weather.reset(level * 31 + 7)
    outside.plan = director.plan(level, level * 977 + 3)
    if outside.district == "square" and outside.plan.boss then -- the finale: every glitch joins into one
      outside.plan.boss = { design = setmetatable({ name = i18n.t("storm.big_glitch") }, { __index = outside.plan.boss.design }),
                            stats = { hp = 30, speed = 1.1, power = 1, size = 4.5 } }
    end
    outside.next = 1
    outside.spawn_timer = 2
    outside.say(i18n.t("storm.go_" .. outside.district), 5)
  end
end

function outside.say(text, seconds) outside.message, outside.message_time = text, seconds or 3 end

local function spawn_next()
  local entry = outside.plan.waves[outside.next]
  local rift = outside.rifts[(outside.next - 1) % #outside.rifts + 1]
  local g = glitch.spawn(entry, rift.x + math.sin(outside.next) * 0.8, rift.z + math.cos(outside.next) * 0.8, false)
  if settings.get("relaxed") then g.speed = g.speed * 0.7 end
  outside.next = outside.next + 1
end

local function storm_update(dt)
  local p = outside.player
  weather.update(dt, p.x, p.z)
  outside.spawn_timer = outside.spawn_timer - dt
  if outside.spawn_timer <= 0 and outside.next <= #outside.plan.waves then
    spawn_next()
    outside.spawn_timer = 3
  end
  if outside.next > #outside.plan.waves and glitch.alive_count(false) == 0 and not outside.boss and outside.plan.boss then
    local r = outside.rifts[1]
    outside.boss = glitch.spawn(outside.plan.boss, r.x, r.z, true)
    outside.say(i18n.t("storm.boss", { name = outside.plan.boss.design.name }), 4)
  end
  if outside.boss and outside.boss.alive then
    outside.boss.summon = outside.boss.summon - dt
    if outside.boss.summon <= 0 and #outside.plan.waves > 0 then
      outside.boss.summon = 7
      glitch.spawn(outside.plan.waves[1], outside.boss.x + 1.5, outside.boss.z, false)
    end
  end
  local damage = glitch.update(dt, p.x, p.z, outside.colliders, outside.home)
  outside.hot = math.max(0, outside.hot - dt)
  if outside.on_lava(p.x, p.z) and outside.hot == 0 then -- the park's glitched tiles: hop off quickly!
    damage, outside.hot = damage + 1, 1
    outside.say(i18n.t("storm.lava"), 2)
  end
  if outside.district == "river" then outside.water = math.min(0.5, outside.water + dt * 0.006) end
  if damage > 0 then
    outside.hp = outside.hp - damage
    outside.flash = 0.35
    bs.tone({ wave = "square", freq = 160, dur = 0.12, vol = 0.3, slide = -200 })
  end
  if outside.hp <= 0 then
    outside.hp = outside.max_hp
    p.x, p.z = outside.home.x, outside.home.z
    outside.say(i18n.t("storm.fainted"), 4)
  end
  local finished = outside.next > #outside.plan.waves and glitch.alive_count() == 0 and (outside.boss or not outside.plan.boss)
  if finished then
    if not outside.won_time then outside.say(i18n.t("storm.calm"), 4) end
    outside.won_time = (outside.won_time or 0) + dt
    if outside.won_time > 3 then outside.done, outside.result = true, "won" end
  end
end

local sheets = {}
function outside.draw_npc(n)
  sheets[n.sheet] = sheets[n.sheet] or bs.texture("library/sprites/" .. n.sheet .. ".png")
  local tex = sheets[n.sheet]
  if not tex then return end
  local _, h = bs.texture_size(tex)
  local rows = h // 16
  bs.draw(quad, { x = n.x, y = 0, z = n.z, scale = 1.5, tex = tex, billboard = true, alpha_test = true,
                  uv = { (n.cell % 8) / 8, (n.cell // 8) / rows, (n.cell % 8 + 1) / 8, (n.cell // 8 + 1) / rows } })
end

-- What a neighbour says depends on how far the story is: before the storms, during them, after the festival.
function outside.npc_line(n)
  local story = require("story")
  local stage = story.finished() and 3 or story.day() >= 5 and 2 or 1
  return i18n.t("npc." .. n.id .. "." .. stage)
end

function outside.near_npc(x, z)
  for _, n in ipairs(village.npcs) do
    if (x - n.x) ^ 2 + (z - n.z) ^ 2 < 4 then return n end
  end
end

function outside.on_lava(x, z)
  for _, l in ipairs(outside.district == "park" and village.districts.park.lava or {}) do
    if x > l[1] and x < l[3] and z > l[2] and z < l[4] then return true end
  end
  return false
end

function outside.update(dt, input)
  if outside.done then return end
  local p = outside.player
  p:update(dt, input, outside.colliders)
  outside.flash = math.max(0, outside.flash - dt)
  outside.wand = math.max(0, outside.wand - dt)
  outside.wand_cd = math.max(0, outside.wand_cd - dt)
  outside.message_time = outside.message_time - dt
  local f = p:forward()
  local fl = math.sqrt(f.x * f.x + f.z * f.z)
  if (input.pressed("interact") or input.pressed("kite_a") or input.pressed("jump")) and outside.wand_cd == 0 then
    outside.wand, outside.wand_cd = 0.25, 0.3
    bs.tone({ wave = "triangle", freq = 1200, dur = 0.08, slide = -2400, vol = 0.25 })
    glitch.zap(p.x, p.z, f.x / fl, f.z / fl, outside.REACH)
  end
  if outside.storm then storm_update(dt) end
  outside.npc = not outside.storm and outside.near_npc(p.x, p.z) or nil
  if outside.npc and input.pressed("interact") then
    outside.say(i18n.t("npc." .. outside.npc.id) .. ": " .. outside.npc_line(outside.npc), 6)
    require("story").event("talked:" .. outside.npc.id)
  end
  local d = village.door
  local near_door = (p.x - d.x) ^ 2 + (p.z - d.z) ^ 2 < 2.5
  outside.at_door = near_door
  if near_door and input.pressed("interact") then
    if outside.storm and not outside.won_time then
      outside.say(i18n.t("storm.not_yet"), 3)
    else
      outside.done, outside.result = true, "home"
    end
  end
end

function outside.draw()
  local p = outside.player
  local ex, ey, ez = p:eye()
  local f = p:forward()
  local night = outside.storm
  bs.sky(night and 23 or 15, night and 1 or 0)
  bs.fog(night and 0.035 or 0.008, 6)
  bs.render_settings({ shadow_radius = 20, exposure = night and 1.1 or 0.85, shafts = night and 0 or 0.25 })
  bs.camera(ex, ey, ez, ex + f.x, ey + f.y, ez + f.z, 72)
  bs.xr_origin(p.x, p.y, p.z, p.yaw)
  if night then weather.draw(cube) end
  for _, part in ipairs(outside.world.parts) do bs.draw(part.mesh, part.opts) end
  for _, prop in ipairs(outside.world.props) do bs.draw(prop.mesh, prop.opts) end
  bs.draw(outside.world.windows, { color = night and { 1, 0.8, 0.45 } or { 0.5, 0.6, 0.7 }, emissive = night and 1.5 or 0, unlit = night })
  local pd = village.pond
  bs.water(pd[1], pd[2], pd[3], pd[4], 0.08)
  bs.water(-1, village.river.z0, 65, village.river.z1, outside.water)
  for _, l in ipairs(night and outside.district == "park" and village.districts.park.lava or {}) do
    bs.draw(cube, { x = (l[1] + l[3]) / 2, y = 0.03, z = (l[2] + l[4]) / 2, sx = (l[3] - l[1]) / 2, sy = 0.02, sz = (l[4] - l[2]) / 2,
                    color = { 1, 0.35 + 0.15 * math.sin(bs.time() * 3), 0.1 }, unlit = true, emissive = 2.5, no_shadow = true })
  end
  local sc = village.screen -- the big screen on the square shows the newest game, or the storm
  local hue = night and outside.district == "square" and (bs.time() * 0.7) % 1 or 0.55
  bs.draw(cube, { x = (sc.x0 + sc.x1) / 2, y = (sc.y0 + sc.y1) / 2, z = sc.z, sx = (sc.x1 - sc.x0) / 2, sy = (sc.y1 - sc.y0) / 2, sz = 0.08,
                  color = { 0.3 + 0.7 * math.abs(math.sin(hue * 6.3)), 0.3 + 0.5 * math.abs(math.sin(hue * 6.3 + 2)), 0.8 },
                  unlit = true, emissive = night and 2 or 0.2, no_shadow = true })
  local fo, t = village.fountain, village.tower
  bs.water(fo[1] + 0.2, fo[2] + 0.2, fo[3] - 0.2, fo[4] - 0.2, 0.75)
  local cx, cy, cz = (t.x0 + t.x1) / 2, t.h - 3, t.z1 + 0.06 -- the clock face; its hands follow the real seconds
  bs.draw(cube, { x = cx, y = cy, z = cz, sx = 1.8, sy = 1.8, sz = 0.04, color = { 0.95, 0.92, 0.8 }, emissive = night and 1 or 0 })
  for i, len in ipairs({ 1.5, 1.1 }) do
    local a = bs.time() * (i == 1 and 0.1 or 0.01) * math.pi * 2
    bs.draw(cube, { x = cx + math.sin(a) * len / 2, y = cy + math.cos(a) * len / 2, z = cz + 0.06, roll = -a,
                    sx = 0.08, sy = len / 2, sz = 0.03, color = { 0.1, 0.1, 0.15 }, no_shadow = true })
  end
  for _, n in ipairs(night and {} or village.npcs) do outside.draw_npc(n) end
  if night then
    for i, pu in ipairs(village.puddles) do if i <= 4 then bs.water(pu[1], pu[2], pu[3], pu[4], 0.03, 0.15, 0.15, 0.2) end end
    for i, l in ipairs(village.lamps) do if i <= 3 then bs.point_light(l[1], 3.2, l[2], 1.4, 1.1, 0.7, 9) end end
    for _, r in ipairs(outside.rifts) do
      bs.draw(cube, { x = r.x, y = 1.4, z = r.z, yaw = bs.time() * 2, roll = bs.time(), scale = 0.6,
                      color = { 0.8, 0.4, 1 }, unlit = true, emissive = 4, no_shadow = true })
      if bs.frames() % 4 == 0 then bs.emit("magic", r.x, 1.4, r.z, 2, 0.4) end
    end
    glitch.draw(quad)
  end
  local rx, rz = math.cos(p.yaw), math.sin(p.yaw)
  bs.draw(cube, { x = ex + f.x * 0.45 + rx * 0.18, y = ey - 0.3, z = ez + f.z * 0.45 + rz * 0.18, yaw = -p.yaw, pitch = 0.5,
                  sx = 0.025, sy = 0.25, sz = 0.025, color = { 0.6, 0.9, 1.0 }, emissive = 1.5 + outside.wand * 8, no_shadow = true })
  if outside.wand > 0 then bs.emit("magic", ex + f.x * 0.8, ey - 0.2, ez + f.z * 0.8, 4, 0.08) end
  outside.draw_hud()
end

function outside.draw_hud()
  local sw, sh = bs.screen_size()
  for i = 1, outside.max_hp do bs.rect(6 + (i - 1) * 12, 6, 9, 9, i <= outside.hp and 0xFF004DFF or 0x5F574FFF) end
  bs.rect(sw / 2 - 1, sh / 2 - 1, 2, 2, 0xFFFFFFFF)
  if outside.storm then
    local left = (#outside.plan.waves - outside.next + 1) + glitch.alive_count(false)
    local text = i18n.t("storm.left", { n = left })
    bs.text(text, sw - bs.text_width(text) - 6, 6, 0xFF77A8FF)
    local b = outside.boss
    if b and b.alive then
      bs.rect(sw / 2 - 80, 20, 160, 6, 0x1D2B53FF)
      bs.rect(sw / 2 - 80, 20, math.floor(160 * b.hp / b.max_hp), 6, 0xFF004DFF)
      bs.text(b.design.name, (sw - bs.text_width(b.design.name)) / 2, 28, 0xFFF1E8FF)
    end
  end
  if outside.npc and not outside.at_door then
    local t = i18n.t("prompt.talk", { name = i18n.t("npc." .. outside.npc.id) })
    bs.text(t, (sw - bs.text_width(t)) / 2, sh / 2 + 16, 0xFFFFFFFF)
  end
  if outside.at_door then
    local t = i18n.t("prompt.door_in")
    bs.text(t, (sw - bs.text_width(t)) / 2, sh / 2 + 16, 0xFFFFFFFF)
  end
  if outside.message and outside.message_time > 0 then
    local lines = require("lib.util").wrap(outside.message, math.floor(sw / 8) - 2)
    for i, line in ipairs(lines) do
      local mw, y = bs.text_width(line), sh - 40 - (#lines - i) * 13
      bs.rect((sw - mw) / 2 - 3, y - 2, mw + 6, 12, 0x000000A0)
      bs.text(line, (sw - mw) / 2, y, 0xFFF1E8FF)
    end
  end
  if outside.flash > 0 then bs.rect(0, 0, sw, sh, 0xFF000000 | math.floor(outside.flash * 300 * settings.flash())) end
end

return outside
