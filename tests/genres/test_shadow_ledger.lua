-- Shadow Ledger (KITE Haskell), played by a bot through its buttons, the way a person would.
local cart = require("kite.cart")

local function play(id, bot, frames)
  local m = bs.kite_new()
  local c = assert(cart.read(id, "sample"))
  local ok, err, line = cart.boot(m, c)
  if not ok then error(id .. ": " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  m:budget(1200000) -- the game must stay well inside the KITE-32's 2,000,000 steps a frame
  local st = bot.new()
  for f = 1, frames do
    m:frame(bot.buttons(st, m))
    local s, e, l = m:status()
    if s == "error" then error(id .. " at frame " .. f .. ": " .. e .. " (line " .. tostring(l) .. ")") end
    if bot.done(st, m) then return m, st, f end
  end
  return m, st, frames
end

describe("Shadow Ledger", function()
  it("can be won: six places, the page and then the Ledger, mostly unseen", function()
    local m, st, f = play("shadow_ledger", require("bot_shadow"), 30000)
    local seen, ratings = 0, {}
    for i = 1, 6 do
      local l = st.levels[i] or { rating = 0, seen = 0 }
      seen = seen + l.seen
      ratings[i] = l.rating
    end
    print("shadow_ledger: " .. f .. " frames, caught " .. st.caught .. " times, spotted " .. seen
          .. " times, ratings " .. table.concat(ratings, " "))
    local w = m:global("app_world")
    expect(w[2]).to_be(5)                         -- the ending
    for i = 1, 6 do expect(ratings[i] >= 2).to_be(true) end
    expect(st.caught <= 2).to_be(true)
    local best = m:global("_save").best
    for i = 0, 5 do expect(best // 5 ^ i % 5 >= 2).to_be(true) end -- a saved rating for every level
  end)
end)
