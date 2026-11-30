-- The backpack: upgrades found inside one game come along into every other game and into the
-- village. A power normalizer keeps cheesy designs (a 9999-speed sword) from breaking the balance.
local progress = require("progress")

local backpack = {}

backpack.LIMITS = { hp = { each = 2, total = 4 }, speed = { each = 0.5, total = 1 }, power = { each = 1, total = 2 } }

-- Clamp one upgrade to its tier; unknown stats count as speed (like the Game Kit does).
function backpack.normalize(stat, amount)
  local lim = backpack.LIMITS[stat] or backpack.LIMITS.speed
  if type(amount) ~= "number" or amount ~= amount then amount = 0 end
  return math.max(0, math.min(lim.each, amount))
end

function backpack.items() return progress.get().backpack or {} end

-- Add what was collected in a cart ({name, stat, amount} lists); returns how many were new.
function backpack.add(collected, source)
  local d = progress.get()
  d.backpack = d.backpack or {}
  local added = 0
  for _, c in ipairs(collected or {}) do
    local stat = backpack.LIMITS[c[2]] and c[2] or "speed"
    d.backpack[#d.backpack + 1] = { name = c[1], stat = stat, amount = backpack.normalize(stat, c[3]), from = source }
    added = added + 1
  end
  progress.save()
  return added
end

-- Total bonus per stat, capped.
function backpack.bonus()
  local t = { hp = 0, speed = 0, power = 0 }
  for _, item in ipairs(backpack.items()) do t[item.stat] = t[item.stat] + item.amount end
  for stat, lim in pairs(backpack.LIMITS) do t[stat] = math.min(lim.total, t[stat]) end
  return t
end

return backpack
