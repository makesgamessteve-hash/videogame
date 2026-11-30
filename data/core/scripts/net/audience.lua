-- KITE-Net's audience: virtual players who really play a published cart (headless, in their own
-- KITE-16) and turn what happened into stars, reviews, bug reports, followers and coins.
local cart = require("kite.cart")

local audience = { FRAMES = 900 }

audience.bots = {
  { name = "PixelPanda", style = "explorer" }, { name = "CodeKoala", style = "speedrunner" },
  { name = "ByteBunny", style = "collector" }, { name = "RoboRaccoon", style = "fighter" },
  { name = "LunaLlama", style = "casual" },
}

-- A job simulates every bot on one cart, a few frames at a time.
function audience.start(c)
  return { cart = c, bot = 0, results = {}, frame = 0, done = false, machine = bs.kite_new() }
end

local function begin_bot(job)
  job.bot = job.bot + 1
  if job.bot > #audience.bots then job.done = true; return end
  local ok, err, line = cart.boot(job.machine, job.cart)
  job.frame = 0
  job.state = { ok = ok, err = err, line = line, last_x = 0, last_y = 0, still = 0, stuck = false, dir = { 1, 0 },
                seed = job.bot * 7919, max_level = 0, score = 0, deaths = 0, won = false, info = {} }
end

local function rnd(st)
  st.seed = (st.seed * 1103515245 + 12345) % 2147483648
  return st.seed / 2147483648
end

local TARGETS = { collector = { loot = true, upgrade = true }, fighter = { enemy = true, boss = true } }

-- Decide the buttons for this frame: {left, right, up, down, a, b}.
function audience.think(style, st, player, things, exit)
  local tx, ty
  local wanted = TARGETS[style]
  if wanted then
    local best
    for _, t in pairs(things or {}) do
      if t.alive and wanted[t.kind] then
        local d = math.abs(t.x - player.x) + math.abs(t.y - player.y)
        if not best or d < best then best, tx, ty = d, t.x, t.y end
      end
    end
  elseif style == "speedrunner" and exit then
    tx, ty = exit[1], exit[2]
  end
  if st.stuck or not tx then
    if st.stuck or rnd(st) < 0.03 then
      local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
      st.dir = dirs[math.floor(rnd(st) * 4) + 1]
      st.stuck = false
    end
    if style == "casual" and rnd(st) < 0.3 then return { false, false, false, false, false, false } end
    return { st.dir[1] < 0, st.dir[1] > 0, st.dir[2] < 0, st.dir[2] > 0, rnd(st) < 0.05, false }
  end
  local dx, dy = tx - player.x, ty - player.y
  return { dx < -2, dx > 2, dy < -2, dy > 2, style == "fighter" and math.abs(dx) + math.abs(dy) < 24, false }
end

local function exit_of(game, info)
  for y, row in ipairs(game.level or {}) do
    for x = 1, #row do
      local tile = (info.tiles or {})[row:sub(x, x)]
      if tile and tile.exit then return { (x - 1) * 16, (y - 1) * 16 } end
    end
  end
end

-- Advance the job by up to `frames` simulated frames. Returns true when every bot has played.
function audience.step(job, frames)
  if job.bot == 0 then begin_bot(job) end
  while frames > 0 and not job.done do
    local st, bot = job.state, audience.bots[job.bot]
    local m = job.machine
    if not st.ok or m:status() == "error" or job.frame >= audience.FRAMES then
      local status, err, line = m:status()
      if status == "error" then st.err, st.line = err, line end
      if status == "error" then st.ok = false end
      job.results[#job.results + 1] = audience.review(bot, st)
      begin_bot(job)
    else
      if job.frame % 15 == 0 then
        st.player, st.things, st.game = m:global("player"), m:global("things"), m:global("game")
        if st.game then
          st.max_level = math.max(st.max_level, st.game.level_number or 0)
          st.score, st.deaths, st.won = st.game.score or 0, st.game.deaths or 0, st.game.won or false
          st.exit = exit_of(st.game, job.cart.info)
        end
        if st.player then
          st.still = (math.abs(st.player.x - st.last_x) + math.abs(st.player.y - st.last_y) < 2) and st.still + 1 or 0
          st.stuck = st.still > 3
          st.moved = st.moved or st.still == 0
          st.last_x, st.last_y = st.player.x, st.player.y
        end
      end
      local pad = st.player and audience.think(bot.style, st, st.player, st.things, st.exit) or {}
      m:frame(pad)
      job.frame = job.frame + 1
      frames = frames - 1
    end
  end
  return job.done
end

-- Turn one play into {name, stars, key, params}.
function audience.review(bot, st)
  if not st.ok then
    return { name = bot.name, stars = 1, key = "review.crash", params = { line = st.line or 0, error = st.err or "?" }, bug = true }
  end
  local stars, key = 3, "review.fun"
  if st.won then stars, key = 5, "review.won"
  elseif st.max_level > 0 then stars = 4 end
  if st.score >= 5 then stars = stars + 1; key = st.won and key or "review.loot" end
  if st.deaths >= 3 then stars = stars - 1; key = "review.hard" end
  if not st.moved then stars, key = 2, "review.boring" end
  stars = math.max(1, math.min(5, stars))
  return { name = bot.name, stars = stars, key = key, params = { score = st.score, level = st.max_level + 1 } }
end

-- Coins and followers earned from a list of reviews.
function audience.rewards(reviews)
  local coins, followers = 0, 0
  for _, r in ipairs(reviews) do
    coins = coins + 1 + math.max(0, r.stars - 2)
    if r.stars >= 4 then followers = followers + 1 end
  end
  return coins, followers
end

return audience
