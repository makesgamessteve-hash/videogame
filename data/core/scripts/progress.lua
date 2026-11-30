-- The player's progress: day, coins, followers, published games and owned shop items.
-- Stored as JSON in the "progress" save.
local json = require("lib.json")

local progress = {}
local DEFAULT = { day = 1, coins = 10, followers = 0, published = {}, owned = {}, pending = {} }

local function defaults(d)
  for k, v in pairs(DEFAULT) do
    if d[k] == nil then d[k] = type(v) == "table" and {} or v end
  end
  return d
end

function progress.get()
  if not progress.data then
    local saved = bs.save_read("progress")
    progress.data = defaults(saved and json.decode(saved) or {})
  end
  return progress.data
end

function progress.save()
  return bs.save_write("progress", json.encode(progress.get()))
end

function progress.reset()
  progress.data = defaults({})
end

function progress.owns(item) return progress.get().owned[item] == true end

-- Spend coins on an item; returns true on success.
function progress.buy(item, price)
  local d = progress.get()
  if d.owned[item] or d.coins < price then return false end
  d.coins = d.coins - price
  d.owned[item] = true
  progress.save()
  return true
end

return progress
