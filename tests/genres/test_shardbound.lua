-- Shardbound, played by a bot through its buttons, the way a person would.
local cart = require("kite.cart")

local function play(id, bot, frames, save)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  if save then m:json("_save", require("lib.json").encode(save)) end
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Shardbound", function()
  it("can be won: three shards, four guardians, and the Hollow King", function()
    local m, st, f = play("shardbound", require("bot_shardbound"), 34000)
    expect(m:global("state")).to_be(6)
    expect(m:global("shards")).to_be(3)
    for _, b in ipairs(m:global("boss_done")) do expect(b).to_be(1) end
    for _, p in ipairs(m:global("party")) do expect(p.lvl >= 17).to_be(true) end
    expect(st.inns >= 4).to_be(true)        -- it rested and saved on the way
    expect(st.deaths <= 1).to_be(true)
    local save = m:global("_save")
    expect(save.wins).to_be(1)
    expect(save.best > 0 and save.best == m:global("played")).to_be(true)
    expect(f < 34000).to_be(true)
  end)

  it("falls to a guardian when the party rushes ahead untrained, and wakes at the inn", function()
    local bot = require("bot_shardbound")
    local levels = bot.LEVELS
    bot.LEVELS = { 1, 1, 1, 1 }
    local rush = setmetatable({ done = function(_, m) return m:global("state") == 5 end }, { __index = bot })
    local m = play("shardbound", rush, 8000)
    bot.LEVELS = levels
    expect(m:global("state")).to_be(5)
    expect(m:global("shards") < 3).to_be(true)
    expect(m:global("_save").ok).to_be(1)   -- it rested in Brindle before going
    for _ = 1, 50 do m:frame({ false, false, false, false, true }) m:frame({}) end
    expect(m:global("state")).to_be(1)
    expect(m:global("map") == 1 or m:global("map") == 2).to_be(true) -- a town with an inn
    expect(m:global("party")[1].hp > 0).to_be(true)
  end)

  it("continues a saved journey from the title", function()
    local save = { ok = 1, s0 = 2, s1 = 3, s2 = 5, s3 = 777, s4 = 2, s6 = 1, s7 = 1, s22 = 4 }
    for p = 0, 2 do
      local b = 27 + p * 7
      save["s" .. b], save["s" .. (b + 1)], save["s" .. (b + 2)] = 50, 10, 9
    end
    local idle = {
      new = function() return { t = 0 } end,
      buttons = function(st) st.t = st.t + 1 return { false, false, false, false, st.t == 3 } end,
      done = function(st) return st.t > 6 end,
    }
    local m = play("shardbound", idle, 10, save)
    expect(m:global("state")).to_be(1)
    expect(m:global("map")).to_be(2)
    expect(m:global("px")).to_be(3)
    expect(m:global("gold")).to_be(777)
    expect(m:global("shards")).to_be(2)
    expect(m:global("inv")[1]).to_be(4)
    expect(m:global("party")[3].lvl).to_be(9)
  end)
end)
