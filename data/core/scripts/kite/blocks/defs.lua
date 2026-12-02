-- KITE Blocks: every block the palette offers. A block has a category, a shape and arguments;
-- `py` turns the already-compiled argument expressions into KITE Python.
-- Shapes: hat (starts a script), stmt, c (holds a body), ifelse (body + else), num, bool.
-- Argument kinds: num, text, bool, button, op, cmp, thing, var, fn (a block made with "define").
local defs = { list = {}, by_op = {} }

defs.categories = {
  { id = "events",   color = 0xFFA300FF },
  { id = "player",   color = 0x29ADFFFF },
  { id = "looks",    color = 0x83769CFF },
  { id = "sound",    color = 0xFF77A8FF },
  { id = "control",  color = 0xE08A1EFF },
  { id = "vars",     color = 0xFF6C24FF },
  { id = "game",     color = 0x00B543FF },
  { id = "operators", color = 0x7CBF3AFF },
  { id = "input",    color = 0x4CBFE6FF },
  { id = "lists",    color = 0xD65CD6FF },
  { id = "funcs",    color = 0x9966FFFF },
}

defs.choices = {
  button = { "A", "B", "LEFT", "RIGHT", "UP", "DOWN", "C", "D", "START" },
  op = { "+", "-", "*", "/", "//", "%" },
  cmp = { "<", ">", "=" },
}

-- The hook each event becomes, and the name its "thing" parameter has.
defs.events = {
  ev_start = { fn = "on_level_start", params = "number" },
  ev_frame = { fn = "update", params = "" },
  ev_button = { fn = "update", params = "" },
  ev_enemy = { fn = "enemy_think", params = "thing" },
  ev_collect = { fn = "on_collect", params = "thing" },
  ev_defeat = { fn = "on_defeat", params = "thing" },
  ev_draw = { fn = "draw", params = "" },
  ev_init = { fn = "start", params = "" },
}

local function add(cat, op, shape, args, py)
  local d = { cat = cat, op = op, shape = shape, args = args or {}, py = py }
  defs.list[#defs.list + 1] = d
  defs.by_op[op] = d
end

local function q(s) return string.format("%q", s) end

-- Already text (a string literal, str(...) or a join)? Then it needs no str() around it.
local S

-- "(a < b)" → "a < b" when the outer parentheses wrap the whole expression.
function defs.bare(x)
  if x:sub(1, 1) ~= "(" or x:sub(-1) ~= ")" then return x end
  local depth = 0
  for i = 1, #x do
    local c = x:sub(i, i)
    if c == "(" then depth = depth + 1 elseif c == ")" then depth = depth - 1 end
    if depth == 0 and i < #x then return x end
  end
  return x:sub(2, -2)
end

function S(x)
  local b = defs.bare(x)
  if b:match('^"') or b:match("^str%(") then return b end
  return "str(" .. x .. ")"
end

-- events
add("events", "ev_start", "hat")
add("events", "ev_frame", "hat")
add("events", "ev_button", "hat", { { "button", "A" } }, function(a) return "if btnp(" .. a[1] .. "):" end)
add("events", "ev_enemy", "hat")
add("events", "ev_collect", "hat")
add("events", "ev_defeat", "hat")
add("events", "ev_draw", "hat")
add("events", "ev_init", "hat")
-- player
add("player", "pl_move", "stmt", { { "num", 1 }, { "num", 0 } }, function(a) return "move(player, " .. a[1] .. ", " .. a[2] .. ")" end)
add("player", "pl_speed", "stmt", { { "num", 1 } }, function(a) return "player.speed = " .. a[1] end)
add("player", "pl_hearts", "stmt", { { "num", 3 } }, function(a)
  return { "player.max_hp = " .. a[1], "player.hp = player.max_hp" }
end)
add("player", "pl_heal", "stmt", { { "num", 1 } }, function(a) return "player.hp = min(player.max_hp, player.hp + " .. a[1] .. ")" end)
add("player", "pl_goto", "stmt", { { "num", 1 }, { "num", 1 } }, function(a)
  return { "player.x = " .. a[1] .. " * TILE", "player.y = " .. a[2] .. " * TILE" }
end)
add("player", "pl_power", "stmt", { { "num", 1 } }, function(a) return "player.power = " .. a[1] end)
-- looks
add("looks", "lk_say", "stmt", { { "text", "Hello!" } }, function(a) return "say(" .. S(a[1]) .. ")" end)
add("looks", "lk_bg", "stmt", { { "num", 1 } }, function(a) return "game.background = " .. a[1] end)
add("looks", "lk_sprite", "stmt", { { "num", 8 } }, function(a) return "player.sprite = " .. a[1] end)
add("looks", "lk_text", "stmt", { { "text", "Hi" }, { "num", 8 }, { "num", 20 } }, function(a)
  return "text(" .. S(a[1]) .. ", " .. a[2] .. ", " .. a[3] .. ", 7)"
end)
add("looks", "lk_circle", "stmt", { { "num", 120 }, { "num", 60 }, { "num", 8 }, { "num", 10 } }, function(a)
  return "circfill(" .. a[1] .. ", " .. a[2] .. ", " .. a[3] .. ", " .. a[4] .. ")"
end)
add("looks", "lk_cls", "stmt", { { "num", 0 } }, function(a) return "cls(" .. a[1] .. ")" end)
add("looks", "lk_box", "stmt", { { "num", 10 }, { "num", 10 }, { "num", 20 }, { "num", 10 }, { "num", 8 } }, function(a)
  return "rectfill(" .. table.concat(a, ", ") .. ")"
end)
add("looks", "lk_frame", "stmt", { { "num", 10 }, { "num", 10 }, { "num", 20 }, { "num", 10 }, { "num", 7 } }, function(a)
  return "rect(" .. table.concat(a, ", ") .. ")"
end)
add("looks", "lk_spr", "stmt", { { "num", 0 }, { "num", 10 }, { "num", 10 } }, function(a)
  return "spr(" .. table.concat(a, ", ") .. ")"
end)
add("looks", "lk_write", "stmt", { { "text", "Hi" }, { "num", 8 }, { "num", 20 }, { "num", 7 } }, function(a)
  return "text(" .. S(a[1]) .. ", " .. a[2] .. ", " .. a[3] .. ", " .. a[4] .. ")"
end)
add("looks", "lk_tr", "num", { { "text", "title" } }, function(a) return "tr(" .. S(a[1]) .. ")" end)
-- sound
add("sound", "snd_note", "stmt", { { "num", 440 }, { "num", 0.2 } }, function(a) return "sfx(" .. a[1] .. ", " .. a[2] .. ", \"square\")" end)
add("sound", "snd_music", "stmt", { { "text", "theme" } }, function(a) return "music(" .. S(a[1]) .. ")" end)
-- control
add("control", "ct_repeat", "c", { { "num", 3 } })
add("control", "ct_if", "c", { { "bool" } })
add("control", "ct_ifelse", "ifelse", { { "bool" } })
add("control", "ct_while", "c", { { "bool" } })
add("control", "ct_for", "c", { { "var" }, { "num", 0 }, { "num", 9 } })
-- variables
add("vars", "var_set", "stmt", { { "var" }, { "num", 0 } }, function(a) return a[1] .. " = " .. a[2] end)
add("vars", "var_change", "stmt", { { "var" }, { "num", 1 } }, function(a) return a[1] .. " += " .. a[2] end)
add("vars", "var_get", "num", { { "var" } }, function(a) return a[1] end)
add("vars", "var_save", "stmt", { { "text", "best" }, { "num", 0 } }, function(a) return "save(" .. S(a[1]) .. ", " .. a[2] .. ")" end)
add("vars", "var_load", "num", { { "text", "best" }, { "num", 0 } }, function(a) return "load(" .. S(a[1]) .. ", " .. a[2] .. ")" end)
-- lists (kept in variables; items count from 0 like in Python)
add("lists", "ls_new", "num", {}, function() return "[]" end)
add("lists", "ls_add", "stmt", { { "var" }, { "num", 0 } }, function(a) return a[1] .. ".append(" .. a[2] .. ")" end)
add("lists", "ls_item", "num", { { "var" }, { "num", 0 } }, function(a) return a[1] .. "[" .. defs.bare(a[2]) .. "]" end)
add("lists", "ls_set", "stmt", { { "var" }, { "num", 0 }, { "num", 0 } }, function(a)
  return a[1] .. "[" .. defs.bare(a[2]) .. "] = " .. a[3]
end)
add("lists", "ls_len", "num", { { "var" } }, function(a) return "len(" .. a[1] .. ")" end)
-- input (KITE-32: mouse and the C, D, START buttons)
add("input", "in_pressed", "bool", { { "button", "A" } }, function(a) return "btnp(" .. a[1] .. ")" end)
add("input", "in_mouse_x", "num", {}, function() return "mouse_x()" end)
add("input", "in_mouse_y", "num", {}, function() return "mouse_y()" end)
add("input", "in_click", "bool", {}, function() return "mouse_btnp(0)" end)
add("input", "in_mouse_down", "bool", {}, function() return "mouse_btn(0)" end)
-- my blocks: define a block once, use it anywhere
add("funcs", "fn_def", "hat", { { "text", "my_block" } })
add("funcs", "fn_call", "stmt", { { "fn" } }, function(a) return a[1] .. "()" end)
add("funcs", "fn_value", "num", { { "fn" } }, function(a) return a[1] .. "()" end)
add("funcs", "fn_return", "stmt", { { "num", 0 } }, function(a) return "return " .. defs.bare(a[1]) end)
-- game
add("game", "gm_spawn", "stmt", { { "thing", "s" }, { "num", 5 }, { "num", 5 } }, function(a)
  return "spawn(" .. a[1] .. ", " .. a[2] .. " * TILE, " .. a[3] .. " * TILE)"
end)
add("game", "gm_score", "stmt", { { "num", 1 } }, function(a) return "game.score += " .. a[1] end)
add("game", "gm_next", "stmt", {}, function() return "start_level(game.level_number + 1)" end)
add("game", "gm_chase", "stmt", { { "num", 1 } }, function(a) return "chase(thing, " .. a[1] .. ")" end)
add("game", "gm_wander", "stmt", { { "num", 0.5 } }, function(a) return "wander(thing, " .. a[1] .. ")" end)
add("game", "gm_score_get", "num", {}, function() return "game.score" end)
add("game", "gm_hearts_get", "num", {}, function() return "player.hp" end)
add("game", "gm_level_get", "num", {}, function() return "game.level_number" end)
add("game", "gm_px", "num", {}, function() return "int(player.x // TILE)" end)
add("game", "gm_py", "num", {}, function() return "int(player.y // TILE)" end)
add("game", "gm_dist", "num", {}, function() return "(distance(thing, player) // TILE)" end)
add("game", "gm_is", "bool", { { "thing", "c" } }, function(a) return "thing.code == " .. a[1] end)
add("game", "gm_boss", "bool", {}, function() return "boss_alive()" end)
add("game", "gm_held", "bool", { { "button", "LEFT" } }, function(a) return "btn(" .. a[1] .. ")" end)
-- operators
add("operators", "op_math", "num", { { "num", 1 }, { "op", "+" }, { "num", 1 } }, function(a)
  return "(" .. a[1] .. " " .. a[2] .. " " .. a[3] .. ")"
end)
add("operators", "op_random", "num", { { "num", 1 }, { "num", 6 } }, function(a) return "randint(" .. a[1] .. ", " .. a[2] .. ")" end)
add("operators", "op_cmp", "bool", { { "num", 1 }, { "cmp", "<" }, { "num", 2 } }, function(a)
  return "(" .. a[1] .. " " .. (a[2] == "=" and "==" or a[2]) .. " " .. a[3] .. ")"
end)
add("operators", "op_and", "bool", { { "bool" }, { "bool" } }, function(a) return "(" .. a[1] .. " and " .. a[2] .. ")" end)
add("operators", "op_or", "bool", { { "bool" }, { "bool" } }, function(a) return "(" .. a[1] .. " or " .. a[2] .. ")" end)
add("operators", "op_not", "bool", { { "bool" } }, function(a) return "(not " .. a[1] .. ")" end)
add("operators", "op_len", "num", { { "text", "Hi" } }, function(a) return "len(" .. S(a[1]) .. ")" end)
add("operators", "op_join", "num", { { "text", "Hi " }, { "text", "1" } }, function(a) return "(" .. S(a[1]) .. " + " .. S(a[2]) .. ")" end)
add("operators", "op_text", "num", { { "text", "Hi" } }, function(a) return S(a[1]) end) -- words as a value (e.g. in a list)

defs.quote = q

function defs.of_category(cat)
  local out = {}
  for _, d in ipairs(defs.list) do if d.cat == cat then out[#out + 1] = d end end
  return out
end

function defs.category(cat)
  for _, c in ipairs(defs.categories) do if c.id == cat then return c end end
end

return defs
