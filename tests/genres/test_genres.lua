-- The genre games, played by bots through their buttons, the way a person would.
local cart = require("kite.cart")

local function play(id, bot, frames)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("genre games", function()
  it("Neon Siege can be won: three levels, key cards, the Warden", function()
    local bot = require("bot_neon")
    local m, st, f = play("neon_siege", bot, 14000)
    expect(m:global("state")).to_be(5)
    expect(m:global("me").kills >= 15).to_be(true)
    expect(m:global("_save").best_time > 0).to_be(true)
    expect(f < 14000).to_be(true)
    expect(st.deaths <= 2).to_be(true)
  end)

  it("Starwing Patrol can be won: five missions in space", function()
    local m, st, f = play("starwing_patrol", require("bot_starwing"), 14000)
    expect(m:global("state")).to_be("end")
    expect(st.losses <= 3).to_be(true)
    expect(m:global("_save").unlocked).to_be(4)
    expect(m:global("_save").best > 0).to_be(true)
  end)

  it("Thistledown Farm: a week of tilling, planting, watering, harvesting and shipping", function()
    local bot = require("bot_farm")
    local st0 = bot.new()
    local m = play("thistledown_farm", { new = function() local s = bot.new(); s.until_day = 8; return s end,
                                         buttons = bot.buttons, done = bot.done }, 30000)
    local farm = m:global("farm")
    expect(farm.day >= 8).to_be(true)
    expect(farm.earned > 0).to_be(true)
    expect(m:global("_save").farm.day).to_be(farm.day)  -- saved every night
    expect(st0.toggle).to_be(false)
  end)

  it("Rooftop Runner can be won: four generated runs over the roofs", function()
    local m, st = play("rooftop_runner", require("bot_runner"), 12000)
    expect(m:global("state")).to_be("won")
    expect(m:global("deaths") <= 15).to_be(true)
    expect(m:global("chips") > 20).to_be(true)
    expect(m:global("_save").best > 0).to_be(true)
  end)

  it("Ashen Depths can be won: three generated floors and the Ash King", function()
    local m, st = play("ashen_depths", require("bot_ashen"), 24000)
    expect(m:global("state")).to_be(5)
    expect(st.deaths <= 2).to_be(true)
    expect(m:global("_save").won).to_be(1)
  end)

  it("Iron Mercs can be won: four squad missions, turn by turn", function()
    local m, st = play("iron_mercs", require("bot_iron"), 8000)
    expect(m:global("app_world")[2]).to_be(6)
    expect(st.losses <= 3).to_be(true)
    expect(m:global("_save").best).to_be(4)
  end)

  it("Ages of Ember can be won: cities, research and the Ember Spire", function()
    local m = play("ages_of_ember", require("bot_ember"), 30000)
    expect(m:global("result")).to_be("spire")
    local mine = 0
    for _, c in ipairs(m:global("cities")) do if c.o == 0 then mine = mine + 1 end end
    expect(mine >= 3).to_be(true)
    expect(m:global("_save").best > 300).to_be(true)
    expect(m:global("_save").wins).to_be(1)
  end)

  it("every sprite sheet is drawn from its art source", function()
    local lib = require("tools.art.lib")
    local n = 0
    for _, file in ipairs(bs.list_dir("scripts/tools/art")) do
      local name = file:match("^(.+)%.lua$")
      if name and name ~= "lib" then
        local spec = require("tools.art." .. name)
        local made, saved = lib.sheet(spec.rows, spec.sprites), bs.png_decode(bs.read("carts/" .. spec.cart .. "/sprites.png"))
        local w, h = bs.texture_size(made)
        expect(select(1, bs.texture_size(saved))).to_be(w)
        for y = 0, h - 1, 3 do
          for x = 0, w - 1, 3 do
            if bs.texture_get(made, x, y) ~= bs.texture_get(saved, x, y) then
              error(spec.cart .. ": sprites.png is out of date at " .. x .. "," .. y .. " (run --tool cartart)")
            end
          end
        end
        n = n + 1
      end
    end
    expect(n >= 1).to_be(true)
    expect(require("tools.cartart")("build/cartart_out")).to_be(n)
  end)

  it("every genre cart has the same texts in English and German", function()
    for _, e in ipairs(cart.list()) do
      local c = e.source == "sample" and cart.read(e.id, "sample")
      local s = c and c.info.strings
      if s then
        for k in pairs(s.en) do expect(s.de[k] ~= nil).to_be(true, e.id .. ": " .. k) end
        for k in pairs(s.de) do expect(s.en[k] ~= nil).to_be(true, e.id .. ": " .. k) end
      end
    end
  end)
end)
