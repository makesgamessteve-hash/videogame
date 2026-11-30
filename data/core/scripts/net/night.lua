-- What happens while you sleep: KITE-Net's players try every game you published today,
-- then the reviews, coins and followers are waiting in the morning.
local progress = require("progress")
local cart = require("kite.cart")
local audience = require("net.audience")

local night = {}

function night.start()
  local d = progress.get()
  night.queue = {}
  for _, ref in ipairs(d.pending) do
    local c = cart.read(ref.id, ref.source)
    if c then night.queue[#night.queue + 1] = { ref = ref, job = audience.start(c) } end
  end
  night.index, night.new_reviews = 1, 0
  return #night.queue
end

-- Simulate up to `frames` frames; returns true when the night is over.
function night.step(frames)
  local item = night.queue[night.index]
  if not item then return true end
  if audience.step(item.job, frames) then
    local d = progress.get()
    local entry
    for _, p in ipairs(d.published) do if p.id == item.ref.id then entry = p end end
    for _, r in ipairs(item.job.results) do entry.reviews[#entry.reviews + 1] = r end
    entry.plays = entry.plays + #item.job.results
    local coins, followers = audience.rewards(item.job.results)
    d.coins, d.followers = d.coins + coins, d.followers + followers
    night.new_reviews = night.new_reviews + #item.job.results
    night.index = night.index + 1
  end
  return night.index > #night.queue
end

function night.progress()
  if #night.queue == 0 then return 1 end
  local item = night.queue[night.index]
  local part = item and math.max(0, item.job.bot - 1) / #audience.bots or 0
  return math.min(1, ((night.index - 1) + part) / #night.queue)
end

function night.finish()
  local d = progress.get()
  d.pending = {}
  d.day = d.day + 1
  progress.save()
  return night.new_reviews
end

-- Put a cart on KITE-Net (players try it tonight). Returns false if it is not complete.
function night.publish(c)
  if #cart.checklist(c) > 0 then return false end
  local d = progress.get()
  local entry
  for _, p in ipairs(d.published) do if p.id == c.id then entry = p end end
  if not entry then
    entry = { id = c.id, source = c.source, title = c.info.title or c.id, day = d.day, plays = 0, reviews = {} }
    d.published[#d.published + 1] = entry
  end
  for _, ref in ipairs(d.pending) do if ref.id == c.id then return true end end
  d.pending[#d.pending + 1] = { id = c.id, source = c.source }
  progress.save()
  require("story").event("published")
  return true
end

function night.stars(entry)
  if #entry.reviews == 0 then return 0 end
  local sum = 0
  for _, r in ipairs(entry.reviews) do sum = sum + r.stars end
  return sum / #entry.reviews
end

return night
