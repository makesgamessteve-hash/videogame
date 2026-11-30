local compile = require("kite.blocks.compile")
local defs = require("kite.blocks.defs")
local cart = require("kite.cart")

local function B(op, args, body, els) return { op = op, args = args or {}, body = body, ["else"] = els } end

describe("blocks compiler", function()
  it("turns events into Game Kit hooks", function()
    local r = compile.run({ vars = { "Münzen" }, scripts = {
      { x = 0, y = 0, blocks = { B("ev_start"), B("pl_speed", { 2 }), B("pl_hearts", { 5 }) } },
      { x = 0, y = 90, blocks = { B("ev_button", { "A" }), B("var_change", { "Münzen", 1 }), B("lk_say", { B("op_join", { "Coins: ", B("var_get", { "Münzen" }) }) }) } },
      { x = 0, y = 200, blocks = { B("pl_speed", { 9 }) } }, -- loose stack: ignored
    } }, "Test")
    local code = r.code
    expect(code:find("def on_level_start%(number%):\n    player.speed = 2\n    player.max_hp = 5") ~= nil).to_be(true)
    expect(code:find("muenzen = 0", 1, true) ~= nil).to_be(true)
    expect(code:find("def update():\n    global muenzen\n    if btnp(A):\n        muenzen += 1", 1, true) ~= nil).to_be(true)
    expect(code:find('say("Coins: " + str(muenzen))', 1, true) ~= nil).to_be(true)
    expect(code:find("speed = 9", 1, true)).to_be(nil)
  end)

  it("nests loops and ifs, and maps lines back to blocks", function()
    local say = B("lk_say", { "hi" })
    local loop = B("ct_repeat", { 2 }, { B("ct_repeat", { 3 }, { say }) })
    local cond = B("ct_ifelse", { B("op_cmp", { B("gm_score_get"), "=", 10 }) }, { B("gm_next") }, {})
    local r = compile.run({ scripts = { { blocks = { B("ev_frame"), loop, cond, B("ct_if", {}, {}) } } } })
    expect(r.code:find("for count in range(2):\n        for count2 in range(3):\n            say(\"hi\")", 1, true) ~= nil).to_be(true)
    expect(r.code:find("if game.score == 10:\n        start_level(game.level_number + 1)\n    else:\n        pass", 1, true) ~= nil).to_be(true)
    expect(r.code:find("if False:\n        pass", 1, true) ~= nil).to_be(true)
    local lines = compile.lines_of(r, say)
    expect(#lines).to_be(1)
    local n = 0
    for line in r.code:gmatch("([^\n]*)\n") do n = n + 1; if n == lines[1] then expect(line:find("say", 1, true) ~= nil).to_be(true) end end
  end)

  it("knows when blocks are misused", function()
    local bad_num = B("pl_speed", { "fast" })
    local _, key, block = compile.run({ scripts = { { blocks = { B("ev_start"), bad_num } } } })
    expect(key).to_be("blk.err_num")
    expect(block).to_be(bad_num)
    expect(select(2, compile.run({ scripts = { { blocks = { B("ev_start"), B("var_set", { "nope", 1 }) } } } }))).to_be("blk.err_var")
    expect(select(2, compile.run({ scripts = { { blocks = { B("ev_frame"), B("gm_chase", { 1 }) } } } }))).to_be("blk.err_thing")
    expect(select(2, compile.run({ scripts = { { blocks = { B("ev_frame"), B("gm_score_get") } } } }))).to_be("blk.err_unknown")
    expect(select(2, compile.run({ scripts = { { blocks = { B("ev_frame"), B("lk_say", { B("pl_speed") }) } } } }))).to_be("blk.err_unknown")
    expect(select(2, compile.run({ scripts = { { blocks = { B("ev_frame"), B("pl_speed", { 1 / 0 }) } } } }))).to_be("blk.err_num")
    local enemy = compile.run({ scripts = { { blocks = { B("ev_enemy"), B("ct_if", { B("op_cmp", { B("gm_dist"), "<", 6 }) }, { B("gm_chase", { 1.5 }) }) } } } })
    expect(enemy.code:find("chase(thing, 1.5)", 1, true) ~= nil).to_be(true)
    expect(select(2, pcall(compile.run, { scripts = { { blocks = { B("ev_frame"), B("lk_say", { setmetatable({}, { __index = function() error("boom", 0) end }) }) } } } }))).to_be("boom")
  end)

  it("names variables like Python wants", function()
    expect(compile.var_name("for")).to_be("my_for")
    expect(compile.var_name("3 lives")).to_be("_3_lives")
    expect(compile.var_name("Größe")).to_be("groesse")
    expect(compile.var_name("")).to_be("_")
  end)

  it("compiles every block in the palette to real KITE Python", function()
    for _, d in ipairs(defs.list) do
      local blk = B(d.op)
      local stack
      if d.shape == "hat" then stack = { blk }
      elseif d.shape == "num" or d.shape == "bool" then
        stack = { B("ev_enemy"), B("ct_if", { B("op_cmp", { d.shape == "num" and blk or 1, "<", 2 }) }, { B("ct_if", { d.shape == "bool" and blk or nil }, {}) }) }
      else stack = { B("ev_collect"), blk } end
      local r, key = compile.run({ vars = { "x" }, scripts = { { blocks = stack } } })
      if d.op == "var_get" or d.op == "var_set" or d.op == "var_change" then
        expect(key).to_be("blk.err_var")
      else
        expect(r ~= nil).to_be(true)
        local m = bs.kite_new()
        local ok = cart.boot(m, { info = { title = "t" }, levels = {}, lang = "blocks" },
          require("lib.json").encode({ scripts = { { blocks = stack } } }))
        expect(ok).to_be(true)
      end
    end
  end)
end)
