local director = require("storm.director")
local glitch = require("storm.glitchlings")
local progress = require("progress")

describe("storm director", function()
  it("normalizes wild designs into the village budget", function()
    local n = director.normalize({ hp = 1e9, speed = 0 / 0 })
    expect(n.hp).to_be(4)
    expect(n.speed).to_be(0.9 + 0.45)          -- NaN speed falls back to 1
    expect(director.normalize({ hp = -5, speed = 99 }).hp).to_be(1)
    expect(director.normalize({ boss = true }).hp).to_be(18)
  end)

  it("plans a night that fits the budget, with one boss", function()
    progress.reset()
    local plan = director.plan(1, 7)
    expect(#plan.waves > 0).to_be(true)
    local spent = 0
    for i, w in ipairs(plan.waves) do
      if i < #plan.waves then spent = spent + w.stats.hp + w.stats.speed end
    end
    expect(spent < 11).to_be(true)              -- budget 8 + 3 is open until the last pick
    expect(plan.boss ~= nil and plan.boss.stats.hp == 18).to_be(true)
    expect(#director.plan(3, 7).waves >= #plan.waves).to_be(true)
  end)
end)

describe("glitchlings", function()
  local entry = { design = {}, stats = { hp = 2, speed = 1, power = 1, size = 1 } }

  it("chase the player and bump for damage", function()
    glitch.reset()
    local g = glitch.spawn(entry, 0, 3)
    local dmg = 0
    for _ = 1, 60 do dmg = dmg + glitch.update(0.1, 0, 0, {}, { x = 20, z = 20 }) end
    expect(dmg >= 1).to_be(true)
    expect(g.z < 1).to_be(true)
  end)

  it("get fixed by the wand only inside its cone", function()
    glitch.reset()
    local g = glitch.spawn(entry, 0, -2)
    expect(glitch.zap(0, 0, 0, 1, 2.5)).to_be(0)   -- looking away
    expect(glitch.zap(0, 0, 0, -1, 2.5)).to_be(1)
    expect(glitch.zap(0, 0, 0, -1, 2.5)).to_be(0)  -- still flashing from the hit
    g.hurt = 0
    glitch.zap(0, 0, 0, -1, 2.5)
    expect(g.alive).to_be(false)
    expect(glitch.alive_count()).to_be(0)
  end)

  it("are pushed out of walls", function()
    glitch.reset()
    local g = glitch.spawn(entry, 0.1, 0)
    glitch.update(0.01, 50, 50, { { min = { x = -1, y = 0, z = -1 }, max = { x = 1, y = 3, z = 1 } } }, { x = 0, z = 0 })
    expect(math.abs(g.x) >= 1 or math.abs(g.z) >= 1).to_be(true)
  end)
end)
