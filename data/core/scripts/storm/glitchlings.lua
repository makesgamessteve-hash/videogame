-- Glitchlings: mischievous creatures that slipped out of the games. The Patch Wand fixes them:
-- they burst into pixel confetti and fly home to their cartridge.
local glitch = { list = {} }

function glitch.reset() glitch.list = {} end

function glitch.spawn(entry, x, z, boss)
  local g = { design = entry.design, hp = entry.stats.hp, max_hp = entry.stats.hp, speed = entry.stats.speed,
              power = entry.stats.power, size = entry.stats.size, x = x, z = z, boss = boss, cooldown = 0,
              hurt = 0, summon = 6, alive = true }
  glitch.list[#glitch.list + 1] = g
  bs.emit("magic", x, 1, z, 30, 0.6)
  return g
end

local function push_out(g, colliders)
  for _, b in ipairs(colliders) do
    local r = 0.35 * g.size
    if g.x + r > b.min.x and g.x - r < b.max.x and g.z + r > b.min.z and g.z - r < b.max.z and b.min.y < 1 then
      local dx1, dx2 = b.max.x - (g.x - r), (g.x + r) - b.min.x
      local dz1, dz2 = b.max.z - (g.z - r), (g.z + r) - b.min.z
      local m = math.min(dx1, dx2, dz1, dz2)
      if m == dx1 then g.x = g.x + dx1 elseif m == dx2 then g.x = g.x - dx2
      elseif m == dz1 then g.z = g.z + dz1 else g.z = g.z - dz2 end
    end
  end
end

-- Move everyone; returns the damage the player takes this step.
function glitch.update(dt, px, pz, colliders, home)
  local damage = 0
  for _, g in ipairs(glitch.list) do
    if g.alive then
      local tx, tz = home.x, home.z
      local dx, dz = px - g.x, pz - g.z
      local d = math.sqrt(dx * dx + dz * dz)
      if d < 14 then tx, tz = px, pz end
      local mx, mz = tx - g.x, tz - g.z
      local ml = math.sqrt(mx * mx + mz * mz)
      if ml > 0.5 then
        g.x = g.x + mx / ml * g.speed * dt
        g.z = g.z + mz / ml * g.speed * dt
      end
      push_out(g, colliders)
      g.cooldown = math.max(0, g.cooldown - dt)
      g.hurt = math.max(0, g.hurt - dt)
      if d < 0.6 + 0.3 * g.size and g.cooldown == 0 then
        damage = damage + g.power
        g.cooldown = 1.2
      end
    end
  end
  return damage
end

-- Patch Wand: everything in a cone in front of the player gets fixed a bit.
function glitch.zap(px, pz, fx, fz, reach)
  local hits = 0
  for _, g in ipairs(glitch.list) do
    if g.alive and g.hurt == 0 then
      local dx, dz = g.x - px, g.z - pz
      local d = math.sqrt(dx * dx + dz * dz)
      if d < reach + 0.4 * g.size and (d < 0.5 or (dx * fx + dz * fz) / d > 0.6) then
        g.hp = g.hp - 1
        g.hurt = 0.3
        hits = hits + 1
        if g.hp <= 0 then
          g.alive = false
          bs.emit("magic", g.x, 0.8, g.z, 60, 0.5 * g.size)
          bs.tone({ wave = "square", freq = 880, dur = 0.15, slide = 1200, vol = 0.3 })
        end
      end
    end
  end
  return hits
end

function glitch.alive_count(boss)
  local n = 0
  for _, g in ipairs(glitch.list) do if g.alive and (boss == nil or g.boss == boss) then n = n + 1 end end
  return n
end

function glitch.draw(quad)
  for _, g in ipairs(glitch.list) do
    if g.alive then
      local wobble = 1 + 0.06 * math.sin(bs.time() * 8 + g.x)
      bs.draw(quad, { x = g.x, y = 0, z = g.z, scale = g.size * wobble, tex = g.design.sheet, uv = g.design.uv, billboard = true,
                      alpha_test = true, emissive = g.hurt > 0 and 3 or 0.4, color = g.hurt > 0 and { 1, 0.6, 0.6, 1 } or nil })
    end
  end
end

return glitch
