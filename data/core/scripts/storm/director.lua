-- The storm director: decides who comes out of the rifts tonight. Glitchlings are made from the
-- enemies and bosses of your published games (popular games more often) plus the built-in carts,
-- and their stats are normalized to a difficulty budget so no design can break the night.
local cart = require("kite.cart")
local progress = require("progress")
local night = require("net.night")
local world3d = require("enter.world3d")

local director = {}

-- Carts that feed the storm, with weights.
function director.sources()
  local out = {}
  for _, p in ipairs(progress.get().published) do
    out[#out + 1] = { id = p.id, source = p.source, weight = 1 + (p.plays or 0) * night.stars(p) / 5 }
  end
  for _, id in ipairs({ "pixel_garden", "dungeon_dash" }) do out[#out + 1] = { id = id, source = "sample", weight = 1 } end
  return out
end

-- Enemy and boss designs from one cart, ready to draw (sheet + uv).
function director.designs(ref)
  local c = cart.read(ref.id, ref.source)
  if not c or not c.sprites then return {} end
  local sheet = bs.png_decode(c.sprites)
  if not sheet then return {} end
  local _, h = bs.texture_size(sheet)
  local out = {}
  for _, t in pairs(c.info.things or {}) do
    if t.type == "enemy" or t.type == "boss" then
      out[#out + 1] = { name = t.name or "?", boss = t.type == "boss", sheet = sheet,
                        uv = world3d.cell_uv(t.sprite or 0, math.max(1, h // 16)), hp = t.hp, speed = t.speed, power = t.power,
                        from = c.info.title or c.id }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Stats in village units: hit points, metres per second, hearts of damage.
function director.normalize(d)
  local function num(v, def) return type(v) == "number" and v == v and v or def end
  if d.boss then return { hp = 18, speed = 1.0, power = 1, size = 3 } end
  return { hp = math.max(1, math.min(4, math.floor(num(d.hp, 2)))), speed = 0.9 + math.max(0, math.min(2, num(d.speed, 1))) * 0.45,
           power = 1, size = 1.1 }
end

local function cost(stats) return stats.hp + stats.speed end

-- The night's plan: a list of regular glitchlings filling the budget, and one boss.
function director.plan(level, seed)
  local s = seed or 1
  local function rnd() s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648 end
  local pool, bosses, total = {}, {}, 0
  for _, ref in ipairs(director.sources()) do
    for _, d in ipairs(director.designs(ref)) do
      if d.boss then bosses[#bosses + 1] = d else
        pool[#pool + 1] = { d = d, w = ref.weight }
        total = total + ref.weight
      end
    end
  end
  local plan, budget = { waves = {}, boss = nil }, 8 + 3 * (level or 1)
  while budget > 0 and #pool > 0 do
    local r, pick = rnd() * total, pool[1]
    for _, p in ipairs(pool) do r = r - p.w; if r <= 0 then pick = p; break end end
    local stats = director.normalize(pick.d)
    plan.waves[#plan.waves + 1] = { design = pick.d, stats = stats }
    budget = budget - cost(stats)
  end
  local bd = bosses[math.floor(rnd() * #bosses) + 1]
  if bd then plan.boss = { design = bd, stats = director.normalize(bd) } end
  return plan
end

return director
