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
      local first = d.args[1] and d.args[1][1]
      if first == "var" or first == "fn" then
        expect(key).to_be(first == "var" and "blk.err_var" or "blk.err_fn")
      else
        expect(r ~= nil).to_be(true)
        local m = bs.kite_new()
        local ok = cart.boot(m, { info = { title = "t" }, levels = {}, lang = "blocks" },
          require("lib.json").encode({ scripts = { { blocks = stack } } }))
        expect(ok).to_be(true)
      end
    end
  end)

  it("writes whole KITE-32 games: lists, loops, my blocks, drawing, input and saves", function()
    local V = function(n) return B("var_get", { n }) end
    local sum = B("fn_def", { "sum up" })
    local prog = { vars = { "board", "i", "total", "best", "clicks", "word" }, scripts = {
      { x = 0, y = 0, blocks = { sum, B("var_set", { "total", 0 }),
        B("ct_for", { "i", 0, B("op_math", { B("ls_len", { "board" }), "-", 1 }) }, {
          B("var_change", { "total", B("ls_item", { "board", V("i") }) }) }),
        B("fn_return", { V("total") }) } },
      { x = 0, y = 100, blocks = { B("ev_init"), B("var_set", { "board", B("ls_new") }),
        B("ct_for", { "i", 1, 4 }, { B("ls_add", { "board", B("op_math", { V("i"), "%", 3 }) }) }),
        B("ls_set", { "board", 0, 5 }), B("var_set", { "word", B("op_text", { "p1" }) }),
        B("var_set", { "word", B("op_text", { B("ls_len", { "board" }) }) }),
        B("ct_while", { B("op_cmp", { V("i"), ">", 0 }) }, { B("var_change", { "i", -1 }) }),
        B("var_set", { "best", B("var_load", { "best", 7 }) }) } },
      { x = 0, y = 200, blocks = { B("ev_frame"),
        B("ct_if", { B("op_or", { B("in_click"), B("in_pressed", { "START" }) }) }, {
          B("var_change", { "clicks", 1 }), B("var_save", { "best", B("fn_value", { "sum up" }) }) }) } },
      { x = 0, y = 300, blocks = { B("ev_draw"), B("lk_cls", { 1 }), B("lk_box", { 0, 0, 10, 10, 8 }),
        B("lk_frame", { 0, 0, 10, 10, 7 }), B("lk_spr", { 0, B("in_mouse_x"), B("in_mouse_y") }),
        B("lk_write", { B("lk_tr", { "hi" }), 2, 2, 7 }), B("fn_call", { "sum up" }) } },
    } }
    local r = compile.run(prog, "Sums")
    expect(r.code:find("def sum_up():\n    global total, i\n", 1, true) == nil).to_be(true) -- globals are sorted
    expect(r.code:find("def sum_up():\n    global i, total\n    total = 0\n    for i in range(0, (len(board) - 1) + 1):", 1, true) ~= nil).to_be(true)
    expect(r.code:find("for i in range(1, 5):\n        board.append((i % 3))", 1, true) ~= nil).to_be(true)
    expect(r.code:find("board[0] = 5", 1, true) ~= nil).to_be(true)
    expect(r.code:find('word = "p1"\n    word = str(len(board))\n', 1, true) ~= nil).to_be(true) -- words as values
    expect(r.code:sub(-9)).to_be("\nstart()\n")
    local m = bs.kite_new()
    local ok = cart.boot(m, { info = { title = "t", machine = "kite32", strings = { en = { hi = "Hi" } } }, levels = {},
      lang = "blocks" }, prog)
    expect(ok).to_be(true)
    m:frame({})
    m:mouse(40, 30, true)
    m:frame({})
    expect(m:global("clicks")).to_be(1)
    expect(m:global("best")).to_be(7)
    expect(m:global("_save").best).to_be(8) -- 5 + 2 + 0 + 1
    expect(#m:global("board")).to_be(4)
  end)

  it("knows which blocks were defined", function()
    local _, key = compile.run({ scripts = { { blocks = { B("ev_frame"), B("fn_call", { "nope" }) } } } })
    expect(key).to_be("blk.err_fn")
    local clash = B("fn_def", { "score" })
    local _, key2, block = compile.run({ vars = { "score" }, scripts = { { blocks = { clash } } } })
    expect(key2).to_be("blk.err_fn")
    expect(block).to_be(clash)
    local r = compile.run({ scripts = { { blocks = { B("fn_def") } }, { blocks = { B("ev_frame"), B("fn_call", { "my_block" }),
      B("ct_for", { "x", 0, 1.5 }) } } } })
    expect(r).to_be(nil)
    r = compile.run({ vars = { "x" }, scripts = { { blocks = { B("fn_def") } }, { blocks = { B("ev_frame"),
      B("fn_call", { "my_block" }), B("ct_for", { "x", 0, 1.5 }) } } } })
    expect(r.code:find("my_block()", 1, true) ~= nil).to_be(true)
    expect(r.code:find("range(0, 1.5 + 1)", 1, true) ~= nil).to_be(true)
  end)
end)
