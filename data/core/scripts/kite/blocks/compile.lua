-- KITE Blocks → KITE Python. Every event block becomes a Game Kit hook; the bodies of all stacks
-- for the same hook are joined in workspace order. Returns the Python text and a map from
-- line number to the block that produced it (for "Show me the Python" and error marking).
local defs = require("kite.blocks.defs")

local compile = {}

-- Hooks in the order they appear in the generated file.
local ORDER = { "on_level_start", "update", "draw", "enemy_think", "on_collect", "on_defeat", "start" }

local RESERVED = {}
for w in ([[False None True and as assert async await break class continue def del elif else except finally for
  from global if import in is lambda nonlocal not or pass raise return try while with yield
  print len range str int float bool abs min max round list obj type randint random choice sqrt sin cos floor ceil
  game player things move spawn say chase wander distance update draw thing number count TILE A B LEFT RIGHT UP DOWN
  btn btnp sfx music text cls spr time start rectfill rect circfill circ line pset sspr pal mouse_x mouse_y
  mouse_btn mouse_btnp save load tr frame on_level_start enemy_think on_collect on_defeat]]):gmatch("%S+") do RESERVED[w] = true end

local FOLD = { ["ä"] = "ae", ["ö"] = "oe", ["ü"] = "ue", ["Ä"] = "Ae", ["Ö"] = "Oe", ["Ü"] = "Ue", ["ß"] = "ss" }

-- A variable's name as a Python identifier ("Münzen" → "muenzen", "for" → "my_for").
function compile.var_name(name)
  local s = tostring(name):gsub(utf8.charpattern, function(c) return FOLD[c] or c end)
  s = s:lower():gsub("[^%w_]", "_")
  if s == "" or s:match("^%d") then s = "_" .. s end
  if RESERVED[s] then s = "my_" .. s end
  return s
end

local function pystr(s)
  return '"' .. tostring(s):gsub('[\\"]', "\\%0"):gsub("\n", "\\n") .. '"'
end

local function fail(key, block) error({ key = key, block = block }, 0) end

local function num_literal(v, block)
  local n = tonumber(v)
  if not n or n ~= n or n == math.huge or n == -math.huge then fail("blk.err_num", block) end
  if n == math.floor(n) and math.abs(n) < 2 ^ 31 then return string.format("%d", n) end
  return string.format("%.6g", n)
end

local expr

-- One argument: a literal for its kind, or a reporter block plugged into the slot.
local function arg(block, i, ctx)
  local spec, v = defs.by_op[block.op].args[i], block.args and block.args[i]
  local kind = spec[1]
  if type(v) == "table" then return expr(v, ctx) end
  if v == nil then v = spec[2] end
  if kind == "num" then return num_literal(v, block)
  elseif kind == "text" then return pystr(v or "")
  elseif kind == "bool" then return "False"
  elseif kind == "thing" then return pystr(v or "")
  elseif kind == "var" then
    if not v or not ctx.vars[v] then fail("blk.err_var", block) end
    return ctx.vars[v]
  elseif kind == "fn" then
    if not v or not ctx.fns[v] then fail("blk.err_fn", block) end
    return ctx.fns[v]
  end
  for _, c in ipairs(defs.choices[kind]) do if c == v then return c end end
  return spec[2]
end

local function args_of(block, ctx)
  local out = {}
  for i = 1, #defs.by_op[block.op].args do out[i] = arg(block, i, ctx) end
  return out
end

local THING_OPS = { gm_chase = true, gm_wander = true, gm_dist = true, gm_is = true }

function expr(block, ctx)
  local d = defs.by_op[block.op]
  if not d or (d.shape ~= "num" and d.shape ~= "bool") then fail("blk.err_unknown", block) end
  if THING_OPS[block.op] and not ctx.thing then fail("blk.err_thing", block) end
  return d.py(args_of(block, ctx))
end

local function emit(ctx, depth, text, block)
  ctx.lines[#ctx.lines + 1] = string.rep("    ", depth) .. text
  ctx.map[#ctx.lines] = block
end

local body

local function statement(block, depth, ctx)
  local d = defs.by_op[block.op]
  if not d or d.shape == "hat" or d.shape == "num" or d.shape == "bool" then fail("blk.err_unknown", block) end
  if THING_OPS[block.op] and not ctx.thing then fail("blk.err_thing", block) end
  if block.op == "var_set" or block.op == "var_change" or block.op == "ct_for" then
    local name = arg(block, 1, ctx)
    ctx.assigned[name] = true
  end
  if block.op == "ct_repeat" then
    ctx.loop = ctx.loop + 1
    local var = ctx.loop == 1 and "count" or "count" .. ctx.loop
    local n = arg(block, 1, ctx)
    emit(ctx, depth, "for " .. var .. " in range(" .. (n:match("^%d+$") and n or "int(" .. n .. ")") .. "):", block)
    body(block.body, depth + 1, ctx)
    ctx.loop = ctx.loop - 1
  elseif block.op == "ct_for" then
    local to = arg(block, 3, ctx)
    to = to:match("^%-?%d+$") and string.format("%d", tonumber(to) + 1) or to .. " + 1"
    emit(ctx, depth, "for " .. arg(block, 1, ctx) .. " in range(" .. defs.bare(arg(block, 2, ctx)) .. ", " .. to .. "):", block)
    body(block.body, depth + 1, ctx)
  elseif block.op == "ct_while" then
    emit(ctx, depth, "while " .. defs.bare(arg(block, 1, ctx)) .. ":", block)
    body(block.body, depth + 1, ctx)
  elseif block.op == "ct_if" or block.op == "ct_ifelse" then
    emit(ctx, depth, "if " .. defs.bare(arg(block, 1, ctx)) .. ":", block)
    body(block.body, depth + 1, ctx)
    if block.op == "ct_ifelse" then
      emit(ctx, depth, "else:", block)
      body(block["else"], depth + 1, ctx)
    end
  else
    local out = d.py(args_of(block, ctx))
    if type(out) == "string" then out = { out } end
    for _, line in ipairs(out) do emit(ctx, depth, line, block) end
  end
end

function body(list, depth, ctx)
  if not list or #list == 0 then return emit(ctx, depth, "pass", nil) end
  for _, b in ipairs(list) do statement(b, depth, ctx) end
end

-- program: {vars = {names}, scripts = {{x, y, blocks = {...}}}}; title for the header comment.
-- Returns {code, map} or nil, error key, block.
function compile.run(program, title)
  local ctx = { vars = {}, fns = {}, map = {}, lines = {}, loop = 0 }
  local var_list = {}
  for _, name in ipairs(program.vars or {}) do
    local py = compile.var_name(name)
    if not ctx.vars[name] then ctx.vars[name] = py; var_list[#var_list + 1] = py end
  end
  -- group the stacks by hook; "define" stacks become functions, in workspace order
  local hooks, order = {}, {}
  for _, script in ipairs(program.scripts or {}) do
    local hat = script.blocks and script.blocks[1]
    local ev = hat and defs.events[hat.op]
    if hat and hat.op == "fn_def" then
      local name = tostring(hat.args and hat.args[1] or defs.by_op.fn_def.args[1][2])
      ev = { fn = compile.var_name(name), params = "" }
      if not ctx.fns[name] then ctx.fns[name] = ev.fn; order[#order + 1] = ev.fn end
      for _, py in pairs(ctx.vars) do if py == ev.fn then return nil, "blk.err_fn", hat end end
    end
    if ev then
      hooks[ev.fn] = hooks[ev.fn] or { params = ev.params, stacks = {} }
      table.insert(hooks[ev.fn].stacks, script.blocks)
    end
  end
  for _, fn in ipairs(ORDER) do order[#order + 1] = fn end
  local ok, err = pcall(function()
    emit(ctx, 0, "# " .. (title or "My game") .. " - made with KITE Blocks", nil)
    emit(ctx, 0, "from kite import *", nil)
    if #var_list > 0 then emit(ctx, 0, "", nil) end
    for _, v in ipairs(var_list) do emit(ctx, 0, v .. " = 0", nil) end
    for _, fn in ipairs(order) do
      local h = hooks[fn]
      if h then
        emit(ctx, 0, "", nil)
        emit(ctx, 0, "", nil)
        local out_lines, out_map = ctx.lines, ctx.map
        ctx.lines, ctx.map, ctx.assigned, ctx.thing = {}, {}, {}, h.params == "thing"
        for _, stack in ipairs(h.stacks) do
          local hat, rest = stack[1], { table.unpack(stack, 2) }
          if hat.op == "ev_button" then
            emit(ctx, 1, defs.by_op.ev_button.py(args_of(hat, ctx)), hat)
            body(rest, 2, ctx)
          else
            for _, blk in ipairs(rest) do statement(blk, 1, ctx) end
          end
        end
        if #ctx.lines == 0 then emit(ctx, 1, "pass", nil) end
        local fn_lines, fn_map, names = ctx.lines, ctx.map, {}
        for name in pairs(ctx.assigned) do names[#names + 1] = name end
        table.sort(names)
        ctx.lines, ctx.map = out_lines, out_map
        emit(ctx, 0, "def " .. fn .. "(" .. h.params .. "):", h.stacks[1][1])
        if #names > 0 then emit(ctx, 1, "global " .. table.concat(names, ", "), nil) end
        for i, line in ipairs(fn_lines) do emit(ctx, 0, line, fn_map[i]) end
      end
    end
    if hooks.start then
      emit(ctx, 0, "", nil)
      emit(ctx, 0, "", nil)
      emit(ctx, 0, "start()", hooks.start.stacks[1][1])
    end
  end)
  if not ok then
    if type(err) ~= "table" then error(err, 0) end
    return nil, err.key, err.block
  end
  return { code = table.concat(ctx.lines, "\n") .. "\n", map = ctx.map }
end

-- Lines produced by one block (for highlighting).
function compile.lines_of(result, block)
  local out = {}
  for i, b in pairs(result.map) do if b == block then out[#out + 1] = i end end
  table.sort(out)
  return out
end

return compile
