-- Frostfall, played by a bot through its buttons, the way a person would; and its rules, one at a time.
local cart = require("kite.cart")
local json = require("lib.json")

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

local LEFT, RIGHT, UP, DOWN, A, B, C, D = 1, 2, 3, 4, 5, 6, 7, 8
local FIRE, SHELTER, CHEST = 19, 20, 22
local W = 64

local function pad(k)
  local p = { false, false, false, false, false, false, false, false, false }
  if k then p[k] = true end
  return p
end
local function run(m, n, k)
  for _ = 1, n do
    m:frame(pad(k))
    local s, e, l = m:status()
    if s == "error" then error(e .. " (line " .. tostring(l) .. ")") end
  end
end
local function press(m, k) run(m, 1, k); run(m, 1) end

-- a fresh machine on the title screen, then a new game once the valley is made
local function boot()
  local m = bs.kite_new()
  assert(cart.boot(m, assert(cart.read("frostfall", "sample"))))
  run(m, 2)
  return m
end
local function new_game()
  local m = boot()
  press(m, A)
  run(m, 12)
  assert(m:global("state") == "play")
  return m
end
local function set(m, name, value) m:json(name, json.encode(value)) end
local function give(m, items)
  local inv = m:global("inv")
  for k, v in pairs(items) do inv[k] = v end
  set(m, "inv", inv)
end
local function ahead(m, dx, dy)
  local x, y = math.floor(m:global("px") / 16), math.floor(m:global("py") / 16)
  return m:global("tile")[(y + dy) * W + x + dx + 1]
end
-- open the bag (C) and use one thing in it
local function use(m, item)
  press(m, C)
  local order = { "wood", "stone", "berry", "meat", "cooked", "fish", "cfish", "fur", "water", "scrap", "cloth", "tin",
    "mush", "axe", "pick", "spear", "torch", "coat", "fire", "shelter", "cabin", "chest", "signal" }
  local inv, at = m:global("inv"), 0
  for _, k in ipairs(order) do
    if k == item then break end
    if inv[k] > 0 then at = at + 1 end
  end
  for _ = 1, at do press(m, DOWN) end
  press(m, A)
  if m:global("state") == "bag" then press(m, C) end -- building closes the bag by itself
end

describe("Frostfall", function()
  it("makes a valley over several frames: wreck, lake, caves, forest and the ridge", function()
    local m = boot()
    press(m, A)
    expect(m:global("state")).to_be("making")
    run(m, 12)
    expect(m:global("state")).to_be("play")
    local count, ridge = {}, 0
    for i, k in ipairs(m:global("tile")) do
      count[k] = (count[k] or 0) + 1
      if m:global("gnd")[i] == 1 then ridge = ridge + 1 end
    end
    expect(count[13]).to_be(5)          -- crates by the wreck
    expect(count[5]).to_be(4)           -- holes in the ice
    expect(count[4] > 60).to_be(true)   -- the frozen lake
    expect(count[11] > 40).to_be(true)  -- cave walls
    expect(count[1] > 300).to_be(true)  -- forest
    expect(ridge).to_be(60)
    expect(m:global("_save").game.day).to_be(1)
  end)

  it("crafts with B and builds a campfire that warms you", function()
    local m = new_game()
    give(m, { wood = 20, stone = 10 })
    press(m, B)
    expect(m:global("state")).to_be("craft")
    press(m, A) -- the axe
    for _ = 1, 4 do press(m, DOWN) end
    press(m, A) -- the campfire
    press(m, A) -- a second one
    press(m, B)
    local inv = m:global("inv")
    expect(inv.axe).to_be(1)
    expect(inv.fire).to_be(2)
    expect(inv.wood).to_be(20 - 3 - 8)
    expect(inv.stone).to_be(10 - 2 - 8)
    use(m, "fire") -- placed in front (you face down at the start)
    expect(ahead(m, 0, 1)).to_be(FIRE)
    expect(#m:global("fires")).to_be(1)
    set(m, "warm", 40)
    run(m, 300)
    expect(m:global("warm") > 40).to_be(true)
  end)

  it("night is cold; a fur coat keeps you warm longer", function()
    local function night(coat)
      local m = new_game()
      give(m, { coat = coat })
      set(m, "mins", 22 * 60)
      set(m, "weather", 0)
      run(m, 1200)
      return m:global("warm")
    end
    local bare, coat = night(0), night(1)
    expect(bare < 85).to_be(true)
    expect(coat > bare).to_be(true)
  end)

  it("rests only in a shelter beside a fire, and the night flies by", function()
    local m = new_game()
    give(m, { fire = 1, shelter = 1 })
    use(m, "shelter") -- below you
    expect(ahead(m, 0, 1)).to_be(SHELTER)
    press(m, A)
    expect(m:global("resting")).to_be(false) -- no fire yet
    press(m, LEFT)
    use(m, "fire") -- to your left
    expect(ahead(m, -1, 0)).to_be(FIRE)
    give(m, { wood = 2 })
    press(m, A) -- the fire menu: add wood twice
    expect(m:global("state")).to_be("fire")
    press(m, A)
    press(m, A)
    press(m, B)
    expect(m:global("fires")[1][2] > 600).to_be(true)
    press(m, DOWN)
    set(m, "mins", 22 * 60)
    press(m, A)
    expect(m:global("resting")).to_be(true)
    local day = m:global("day")
    run(m, 200)
    expect(m:global("day")).to_be(day + 1)
    expect(m:global("_save").game.day).to_be(day + 1) -- saved in the morning
    press(m, A)
    expect(m:global("resting")).to_be(false)
  end)

  it("stores things in a chest", function()
    local m = new_game()
    give(m, { chest = 1, wood = 10 })
    use(m, "chest")
    expect(ahead(m, 0, 1)).to_be(CHEST)
    press(m, A)
    expect(m:global("state")).to_be("chest")
    for _ = 1, 3 do press(m, RIGHT) end
    press(m, LEFT)
    expect(m:global("inv").wood).to_be(8)
    press(m, A) -- store everything
    press(m, B)
    expect(m:global("inv").wood).to_be(0)
    expect(m:global("chests")[1][2].wood).to_be(10)
  end)

  it("the signal fire only stands on the ridge", function()
    local m = new_game()
    give(m, { signal = 1 })
    use(m, "signal")
    expect(m:global("inv").signal).to_be(1)
    expect(m:global("msg")).to_be("The signal must go on the ridge.")
  end)

  it("draws blood only while GORE is on", function()
    local function hunt(gore)
      local m = new_game()
      set(m, "GORE", gore)
      local r
      for _, a in ipairs(m:global("animals")) do if a.kind == 0 then r = a break end end
      set(m, "px", r.x + 10)
      set(m, "py", r.y)
      run(m, 1, A)
      return m
    end
    local on, off = hunt(true), hunt(false)
    expect(on:global("inv").fur).to_be(1)
    expect(off:global("inv").fur).to_be(1)
    expect(#(on:global("decals") or {})).to_be(1)
    expect(#(off:global("decals") or {})).to_be(0)
  end)

  it("freezing to death ends the game and clears the save", function()
    local m = new_game()
    set(m, "mins", 23 * 60)
    set(m, "warm", 0)
    set(m, "hp", 2)
    run(m, 200)
    expect(m:global("state")).to_be("end")
    expect(m:global("result")).to_be("lost")
    expect(m:global("cause")).to_be("cause_cold")
    expect(m:global("_save").game).to_be(nil)
    expect(m:global("_save").best).to_be(1)
    press(m, A)
    expect(m:global("state")).to_be("title")
  end)

  it("Continue picks up the morning save", function()
    local m = new_game()
    give(m, { wood = 7 })
    set(m, "mins", 6 * 60 - 1)
    run(m, 20)
    local saved = m:global("_save")
    expect(saved.game.inv.wood).to_be(7)
    local m2 = boot()
    set(m2, "_save", saved)
    set(m2, "has_save", true)
    press(m2, A) -- the first line is Continue
    expect(m2:global("state")).to_be("play")
    expect(m2:global("inv").wood).to_be(7)
    expect(m2:global("tile")[1]).to_be(saved.game.tile[1])
  end)

  it("can be won: ten days in the snow, a camp, and the signal fire on the ridge", function()
    local m, st, f = play("frostfall", require("bot_frostfall"), 40000)
    print("frostfall: " .. f .. " frames, day " .. m:global("day") .. ", hp " .. math.floor(m:global("hp")) ..
          ", wolf fights " .. st.fights)
    expect(m:global("result")).to_be("won")
    expect(m:global("signal_lit")).to_be(true)
    expect(m:global("day") >= 11).to_be(true)
    expect(m:global("_save").best >= 11).to_be(true)
    expect(m:global("_save").wins).to_be(1)
    expect(m:global("_save").game).to_be(nil) -- a finished game leaves no save behind
  end)
end)
