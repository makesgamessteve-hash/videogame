-- The KITE Blocks editor: a palette of blocks on the left, the workspace on the right. Drag blocks
-- out, snap them together, tap fields to change them. Works with mouse, touch and a gamepad
-- cursor. "Python" shows the generated code next to the blocks.
local defs = require("kite.blocks.defs")
local compile = require("kite.blocks.compile")
local keyboard = require("kite.keyboard")
local json = require("lib.json")
local i18n = require("i18n")

local E = {}
E.__index = E

local PAL_W, TOP, ROW, INDENT, SNAP = 170, 20, 14, 10, 12
local TEXT, DARK, FIELD, PANEL, BG, RED = 0xFFFFFFFF, 0x101828FF, 0xF2F2F2FF, 0x1D2B53FF, 0x151C30FF, 0xFF004DFF
-- height of the category tabs, two per row
local TABS_H = ((#defs.categories + 1) // 2) * 10 + 6
local NUMPAD = { "7", "8", "9", "4", "5", "6", "1", "2", "3", "-", "0", ".", "<-", "OK" }

local function darker(c)
  local r, g, b = (c >> 24) & 255, (c >> 16) & 255, (c >> 8) & 255
  return ((r * 3 // 5) << 24) | ((g * 3 // 5) << 16) | ((b * 3 // 5) << 8) | 255
end

-- text: the .blocks JSON; info: the cart's info (for thing names).
function E.new(text, info)
  local program = json.decode(text or "") or {}
  if type(program) ~= "table" then program = {} end
  program.version, program.vars, program.scripts = 1, program.vars or {}, program.scripts or {}
  local e = setmetatable({ program = program, info = info or {}, cat = "events", pal_top = 0, ws_x = 0, ws_y = 0,
                           py_top = 0, py_left = 0, show_python = false, dirty = false, cursor = { x = 240, y = 135 },
                           pad_was = false, w = 480, h = 238 }, E)
  return e
end

function E:text() return json.encode(self.program) end

-- ---------------------------------------------------------------- labels & measuring

local function label_parts(op)
  local s = i18n.t("blk." .. op)
  local parts, pos = {}, 1
  for a, n, b in s:gmatch("()({%d})()") do
    if a > pos then parts[#parts + 1] = s:sub(pos, a - 1) end
    parts[#parts + 1] = tonumber(n:sub(2, -2))
    pos = b
  end
  if pos <= #s then parts[#parts + 1] = s:sub(pos) end
  return parts
end

local function text_w(s) return utf8.len(s) * 8 end

function E:field_text(kind, v)
  if kind == "thing" then
    local t = (self.info.things or {})[v]
    return t and t.name or tostring(v or "?")
  elseif kind == "num" then
    local n = tonumber(v)
    if n and n == math.floor(n) then return string.format("%d", n) end
    return tostring(v)
  elseif kind == "bool" then return ""
  end
  return tostring(v or "?")
end

local function arg_value(block, i)
  local v = block.args and block.args[i]
  if v == nil then v = defs.by_op[block.op].args[i][2] end
  return v
end

-- Inline width/height of a block's label row (without children bodies).
function E:measure(block)
  local d = defs.by_op[block.op]
  local w, h = 6, 10
  for _, p in ipairs(label_parts(block.op)) do
    if type(p) == "string" then w = w + text_w(p)
    else
      local v = arg_value(block, p)
      if type(v) == "table" then
        local cw, ch = self:measure(v)
        w, h = w + cw + 2, math.max(h, ch + 2)
      else
        w = w + math.max(10, text_w(self:field_text(d.args[p][1], v)) + 4) + 2
      end
    end
  end
  if d.shape == "num" or d.shape == "bool" then return w + 4, h end
  return math.max(w + 6, 40), h + 4
end

-- ---------------------------------------------------------------- layout
-- Lays out a list of blocks starting at (x, y). Records hit boxes, slots and drop spots.

function E:layout_list(list, x, y, out, stack_id)
  for i, b in ipairs(list) do
    local d = defs.by_op[b.op]
    local w, h = self:measure(b)
    if d.shape == "hat" then h = h + 4 end
    local box = { block = b, list = list, index = i, x = x, y = y, w = w, h = h, d = d, stack = stack_id }
    out.boxes[#out.boxes + 1] = box
    self:layout_row(b, x, y + (d.shape == "hat" and 4 or 0), h - (d.shape == "hat" and 4 or 0), out)
    y = y + h
    if d.shape == "c" or d.shape == "ifelse" then
      b.body = b.body or {}
      out.drops[#out.drops + 1] = { list = b.body, index = 1, x = x + INDENT, y = y }
      y = self:layout_list(b.body, x + INDENT, y, out, stack_id)
      if #b.body == 0 then y = y + 10 end
      if d.shape == "ifelse" then
        b["else"] = b["else"] or {}
        box.else_y = y
        y = y + 12
        out.drops[#out.drops + 1] = { list = b["else"], index = 1, x = x + INDENT, y = y }
        y = self:layout_list(b["else"], x + INDENT, y, out, stack_id)
        if #b["else"] == 0 then y = y + 10 end
      end
      box.bottom = y
      y = y + 6
    end
    box.full_h = y - box.y
    if d.shape ~= "num" and d.shape ~= "bool" then
      out.drops[#out.drops + 1] = { list = list, index = i + 1, x = x, y = y }
    end
  end
  return y
end

-- Slots (fields and plugged-in reporters) of one row.
function E:layout_row(b, x, y, h, out)
  local d = defs.by_op[b.op]
  local cx = x + 4
  for _, p in ipairs(label_parts(b.op)) do
    if type(p) == "string" then cx = cx + text_w(p)
    else
      local v, kind = arg_value(b, p), d.args[p][1]
      if type(v) == "table" then
        local cw, ch = self:measure(v)
        local box = { block = v, parent = b, slot = p, x = cx + 1, y = y + (h - ch) // 2, w = cw, h = ch, d = defs.by_op[v.op] }
        out.boxes[#out.boxes + 1] = box
        self:layout_row(v, box.x, box.y, ch, out)
        cx = cx + cw + 2
      else
        local fw = math.max(10, text_w(self:field_text(kind, v)) + 4)
        out.slots[#out.slots + 1] = { block = b, slot = p, kind = kind, x = cx + 1, y = y + (h - 10) // 2, w = fw, h = 10 }
        cx = cx + fw + 2
      end
    end
  end
end

function E:layout()
  local out = { boxes = {}, slots = {}, drops = {} }
  for si, s in ipairs(self.program.scripts) do
    local y0 = #out.boxes
    s.bottom = self:layout_list(s.blocks, s.x, s.y, out, si)
    if #s.blocks > 0 and defs.by_op[s.blocks[1].op].shape ~= "hat" and defs.by_op[s.blocks[1].op].shape ~= "num"
       and defs.by_op[s.blocks[1].op].shape ~= "bool" then
      out.drops[#out.drops + 1] = { list = s.blocks, index = 1, x = s.x, y = s.y, above = true }
    end
    s.loose = not (s.blocks[1] and defs.by_op[s.blocks[1].op].shape == "hat")
    for i = y0 + 1, #out.boxes do out.boxes[i].loose = s.loose end
  end
  return out
end

-- ---------------------------------------------------------------- drawing

local function draw_block_shape(cv, box, color, outline)
  local d, x, y, w, h = box.d, box.x, box.y, box.w, box.h
  local dark = darker(color)
  if d.shape == "num" then
    cv:fill(x + 1, y, w - 2, h, color); cv:fill(x, y + 1, w, h - 2, color)
  elseif d.shape == "bool" then
    cv:fill(x + 3, y, w - 6, h, color)
    for i = 0, 2 do cv:fill(x + i, y + 3 - i, 1, h - 6 + 2 * i, color); cv:fill(x + w - 1 - i, y + 3 - i, 1, h - 6 + 2 * i, color) end
  else
    local top = y
    if d.shape == "hat" then
      cv:fill(x + 2, y, 30, 2, color); cv:fill(x, y + 2, 40, 2, color)
      top = y + 4
    end
    cv:fill(x, top, w, y + h - top, color)
    cv:fill(x + 8, top, 8, 1, dark) -- the puzzle notch
    if d.shape == "c" or d.shape == "ifelse" then
      cv:fill(x, y + h, INDENT, box.bottom - (y + h), color)
      if box.else_y then cv:fill(x, box.else_y, math.max(40, w // 2), 12, color) end
      cv:fill(x, box.bottom, 40, 6, color)
    end
  end
  if outline then cv:rect(x - 1, y - 1, w + 2, (box.full_h or h) + 2, outline) end
end

function E:draw_box(cv, box, ox, oy, highlight)
  local d = box.d
  local cat = defs.category(d.cat)
  local color = box.loose and darker(cat.color) or cat.color
  local shifted = { d = d, x = box.x - ox, y = box.y - oy, w = box.w, h = box.h, full_h = box.full_h,
                    bottom = box.bottom and box.bottom - oy, else_y = box.else_y and box.else_y - oy }
  local outline = (box.block == self.error_block and RED) or (box.block == self.selected and 0xFFFFFFFF) or highlight
  draw_block_shape(cv, shifted, color, outline)
  local y = shifted.y + (d.shape == "hat" and 4 or 0)
  local h = box.h - (d.shape == "hat" and 4 or 0)
  local cx = shifted.x + 4
  for _, p in ipairs(label_parts(box.block.op)) do
    if type(p) == "string" then
      cv:text(p, cx, y + (h - 8) // 2, TEXT)
      cx = cx + text_w(p)
    else
      local v = arg_value(box.block, p)
      if type(v) == "table" then cx = cx + self:measure(v) + 2
      else
        local s = self:field_text(d.args[p][1], v)
        local fw = math.max(10, text_w(s) + 4)
        local kind = d.args[p][1]
        if kind == "bool" then cv:fill(cx + 1, y + (h - 10) // 2, fw, 10, darker(color))
        else
          cv:fill(cx + 1, y + (h - 10) // 2, fw, 10, (kind == "num" or kind == "text") and FIELD or darker(color))
          cv:text(s, cx + 3, y + (h - 8) // 2 + 1, (kind == "num" or kind == "text") and DARK or TEXT)
        end
        cx = cx + fw + 2
      end
    end
  end
  if box.else_y then cv:text(i18n.t("blk.else"), shifted.x + 4, shifted.else_y + 2, TEXT) end
end

local function draw_layout(self, cv, lay, ox, oy)
  -- C-blocks first so their insides draw on top
  for _, box in ipairs(lay.boxes) do self:draw_box(cv, box, ox, oy) end
end

-- Palette entries for the current category, laid out from y.
function E:palette_layout()
  local out = { boxes = {}, slots = {}, drops = {} }
  local y = TOP + TABS_H - self.pal_top
  for _, d in ipairs(defs.of_category(self.cat)) do
    local b = { op = d.op, args = {} }
    if d.args[1] and d.args[1][1] == "var" then b.args[1] = self.program.vars[1] end
    if d.args[1] and d.args[1][1] == "fn" then b.args[1] = self:functions()[1] end
    local lay = { boxes = {}, slots = {}, drops = {} }
    local bottom = self:layout_list({ b }, 4, y, lay)
    for _, box in ipairs(lay.boxes) do box.palette = true; out.boxes[#out.boxes + 1] = box end
    y = bottom + 4
  end
  if self.cat == "vars" then out.new_var = { x = 4, y = y, w = 120, h = 12 } end
  return out
end

function E:tabs()
  local t = {}
  for i, c in ipairs(defs.categories) do
    t[i] = { id = c.id, color = c.color, x = 2 + ((i - 1) % 2) * 84, y = TOP + 1 + ((i - 1) // 2) * 10, w = 82, h = 10 }
  end
  return t
end

function E:areas()
  local a
  if self.show_python then
    a = { ws = { x = 0, y = TOP, w = 250, h = self.h }, py = { x = 252, y = TOP, w = 228, h = self.h } }
  else
    a = { pal = { x = 0, y = TOP, w = PAL_W, h = self.h }, ws = { x = PAL_W + 2, y = TOP, w = 480 - PAL_W - 2, h = self.h } }
  end
  a.trash = { x = a.ws.x + a.ws.w - 22, y = a.ws.y + a.ws.h - 22, w = 20, h = 20 }
  return a
end

function E:draw(cv)
  local a = self:areas()
  self.tex = self.tex or {}
  local function pane(name, r)
    local t = self.tex[name]
    if not t or t.w ~= r.w then t = { tex = bs.texture_new(r.w, r.h), w = r.w }; self.tex[name] = t end
    return t.tex
  end
  -- workspace
  local ws = pane("ws", a.ws)
  ws:clear(BG)
  for gx = (-self.ws_x) % 24, a.ws.w, 24 do for gy = (-self.ws_y) % 24, a.ws.h, 24 do ws:pset(gx, gy, 0x2A3550FF) end end
  local lay = self:layout()
  draw_layout(self, ws, lay, self.ws_x, self.ws_y)
  if self.drag and self.drag.target then
    local t = self.drag.target
    ws:fill(t.x - self.ws_x, t.y - self.ws_y - 1, 40, 2, 0xFFFFFFFF)
  end
  ws:fill(a.ws.w - 22, a.ws.h - 22, 20, 20, self.drag and 0x7E2553FF or PANEL)
  ws:text("X", a.ws.w - 16, a.ws.h - 16, TEXT)
  cv:blit(ws, 0, 0, a.ws.w, a.ws.h, a.ws.x, a.ws.y, false, 1)
  if a.pal then
    local pal = pane("pal", a.pal)
    pal:clear(PANEL)
    for _, tab in ipairs(self:tabs()) do
      pal:fill(tab.x, tab.y - TOP, tab.w, tab.h - 1, tab.id == self.cat and tab.color or darker(tab.color))
    end
    local pl = self:palette_layout()
    for _, box in ipairs(pl.boxes) do self:draw_box(pal, box, 0, TOP) end
    if pl.new_var then
      pal:fill(pl.new_var.x, pl.new_var.y - TOP, pl.new_var.w, pl.new_var.h, 0x2A3550FF)
      pal:text("+ " .. i18n.t("blk.new_var"), pl.new_var.x + 2, pl.new_var.y - TOP + 2, TEXT)
    end
    pal:fill(0, 0, a.pal.w, TABS_H - 4, PANEL)
    for _, tab in ipairs(self:tabs()) do
      pal:fill(tab.x, tab.y - TOP, tab.w, tab.h - 1, tab.id == self.cat and tab.color or darker(tab.color))
      pal:text(i18n.t("blk.cat." .. tab.id):sub(1, 10), tab.x + 2, tab.y - TOP + 1, TEXT)
    end
    cv:blit(pal, 0, 0, a.pal.w, a.pal.h, a.pal.x, a.pal.y, false, 1)
  end
  if a.py then self:draw_python(cv, pane("py", a.py), a.py) end
  if self.drag then
    for _, box in ipairs(self.drag.lay.boxes) do self:draw_box(cv, box, 0, 0) end
  end
  if self.edit then self:draw_edit(cv) end
  if self.pad_cursor then
    local c = self.cursor
    cv:fill(c.x - 4, c.y, 9, 1, TEXT); cv:fill(c.x, c.y - 4, 1, 9, TEXT)
  end
end

function E:python()
  local r, key, block = compile.run(self.program, self.info.title)
  self.compiled, self.compile_error, self.error_block = r, key and i18n.t(key), block
  return r
end

function E:draw_python(cv, tex, r)
  tex:clear(0x0B0F1CFF)
  local res = self.compiled
  if not res then
    tex:text(self.compile_error or "", 4, 4, RED)
  else
    local hl = {}
    if self.selected then for _, n in ipairs(compile.lines_of(res, self.selected)) do hl[n] = true end end
    local n = 0
    for line in res.code:gmatch("([^\n]*)\n") do
      n = n + 1
      local y = 4 + (n - 1) * 10 - self.py_top
      if hl[n] then tex:fill(0, y - 1, r.w, 10, 0x2A3550FF) end
      if y > -10 and y < r.h then tex:text(line, 4 - self.py_left, y, line:find("^%s*#") and 0x7E8C99FF or 0xE8E8E8FF) end
    end
  end
  cv:blit(tex, 0, 0, r.w, r.h, r.x, r.y, false, 1)
end

-- ---------------------------------------------------------------- field editing

local function edit_rect() return { x = 150, y = 60, w = 180, h = 140 } end

function E:open_field(slot)
  local kind = slot.kind
  local cur = arg_value(slot.block, slot.slot)
  if kind == "num" or kind == "text" then
    self.edit = { slot = slot, kind = kind, value = kind == "num" and self:field_text("num", cur) or tostring(cur or "") }
    return
  end
  local options
  if kind == "var" then options = self.program.vars
  elseif kind == "fn" then options = self:functions()
  elseif kind == "thing" then
    options = {}
    for code in pairs(self.info.things or {}) do options[#options + 1] = code end
    table.sort(options)
  else options = defs.choices[kind] or {} end
  if #options == 0 then
    if kind == "var" then self:ask_new_var() end
    return
  end
  local i = 0
  for k, o in ipairs(options) do if o == cur then i = k end end
  slot.block.args = slot.block.args or {}
  slot.block.args[slot.slot] = options[i % #options + 1]
  self.dirty = true
end

-- Names of the blocks made with "define", in workspace order.
function E:functions()
  local out = {}
  for _, s in ipairs(self.program.scripts) do
    local hat = s.blocks[1]
    if hat and hat.op == "fn_def" then out[#out + 1] = tostring(arg_value(hat, 1)) end
  end
  return out
end

function E:ask_new_var()
  self.edit = { kind = "newvar", value = "" }
end

function E:edit_keys()
  local r = edit_rect()
  if self.edit.kind == "num" then
    local keys = {}
    for i, k in ipairs(NUMPAD) do
      keys[i] = { label = k, x = r.x + 8 + ((i - 1) % 3) * 56, y = r.y + 26 + ((i - 1) // 3) * 22, w = 52, h = 18 }
    end
    keys[#keys].x, keys[#keys].w = r.x + 64, 108
    return keys
  end
  local keys = keyboard.layout(0, 270 - keyboard.h, 480)
  keys[#keys + 1] = { label = "OK", x = r.x + r.w - 40, y = r.y + 4, w = 36, h = 14 }
  return keys
end

function E:finish_edit()
  local ed = self.edit
  self.edit = nil
  if ed.kind == "newvar" then
    local name = ed.value:gsub("^%s+", ""):gsub("%s+$", "")
    if name ~= "" then
      for _, v in ipairs(self.program.vars) do if v == name then return end end
      table.insert(self.program.vars, name)
      self.dirty = true
    end
    return
  end
  local v = ed.value
  if ed.kind == "num" then v = tonumber(v) or 0 end
  ed.slot.block.args = ed.slot.block.args or {}
  ed.slot.block.args[ed.slot.slot] = v
  self.dirty = true
end

function E:edit_press(label)
  local ed = self.edit
  if label == "OK" or label == "enter" then return self:finish_edit() end
  if label == "<-" then ed.value = ed.value:sub(1, utf8.offset(ed.value, -1) and utf8.offset(ed.value, -1) - 1 or 0); return end
  local ch = ed.kind == "num" and label or keyboard.press(label)
  if ch and ch ~= "newline" and ch ~= "backspace" and #ed.value < 24 then
    if ed.kind == "num" and not ch:match("^[%d%.%-]$") then return end
    ed.value = ed.value .. ch
  elseif ch == "backspace" then self:edit_press("<-") end
end

function E:draw_edit(cv)
  local r = edit_rect()
  cv:fill(r.x, r.y, r.w, self.edit.kind == "num" and r.h or 24, PANEL)
  cv:rect(r.x, r.y, r.w, self.edit.kind == "num" and r.h or 24, 0xFFA300FF)
  local title = self.edit.kind == "newvar" and i18n.t("blk.new_var") .. ":" or ""
  cv:text(title .. self.edit.value .. "_", r.x + 6, r.y + 8, TEXT)
  for _, k in ipairs(self:edit_keys()) do
    if self.edit.kind == "num" or k.label == "OK" then
      cv:fill(k.x, k.y, k.w, k.h, 0x2A3550FF)
      cv:text(k.label, k.x + (k.w - text_w(k.label)) // 2, k.y + (k.h - 8) // 2, TEXT)
    end
  end
  if self.edit.kind ~= "num" then keyboard.draw(cv, keyboard.layout(0, 270 - keyboard.h, 480)) end
end

-- ---------------------------------------------------------------- input

local function inside(r, x, y) return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

local function find_box(boxes, x, y)
  -- innermost (last drawn) box wins; C-blocks count only their label row
  for i = #boxes, 1, -1 do
    local b = boxes[i]
    if inside(b, x, y) then return b end
  end
end

-- Pick up a block (and everything below it) from the workspace.
function E:pick(box)
  local stack
  if box.parent then
    stack = { box.block }
    box.parent.args[box.slot] = nil
  else
    stack = {}
    for i = #box.list, box.index, -1 do table.insert(stack, 1, table.remove(box.list, i)) end
  end
  self:prune()
  return stack
end

-- Drop empty scripts.
function E:prune()
  for i = #self.program.scripts, 1, -1 do
    if #self.program.scripts[i].blocks == 0 then table.remove(self.program.scripts, i) end
  end
end

function E:start_drag(stack, px, py, bx, by)
  self.drag = { stack = stack, dx = px - bx, dy = py - by, px = px, py = py }
  self:update_drag(px, py)
end

function E:update_drag(px, py)
  local d = self.drag
  d.px, d.py = px, py
  local x, y = px - d.dx, py - d.dy
  d.lay = { boxes = {}, slots = {}, drops = {} }
  d.height = self:layout_list(d.stack, x, y, d.lay) - y
  -- find a snap target in workspace coordinates
  local a = self:areas()
  local wx, wy = x - a.ws.x + self.ws_x, y - a.ws.y + self.ws_y
  d.target, d.slot = nil, nil
  local first = defs.by_op[d.stack[1].op]
  if first.shape == "num" or first.shape == "bool" then
    local lay = self:layout()
    for _, s in ipairs(lay.slots) do
      local ok = (first.shape == "bool" and s.kind == "bool") or (first.shape == "num" and (s.kind == "num" or s.kind == "text"))
      if ok and inside({ x = s.x - 6, y = s.y - 6, w = s.w + 12, h = s.h + 12 }, wx, wy) then d.slot = s end
    end
  elseif first.shape ~= "hat" then
    local best = SNAP * SNAP
    for _, t in ipairs(self:layout().drops) do
      local dist = (t.x - wx) ^ 2 + (t.y - wy) ^ 2
      if dist < best then best, d.target = dist, t end
    end
  end
end

function E:drop()
  local d = self.drag
  self.drag = nil
  local a = self:areas()
  local over_ws = inside(a.ws, d.px, d.py) and not inside(a.trash, d.px, d.py)
  if not over_ws then self.dirty = true; return end -- dropped on the palette or the trash: gone
  if d.slot then
    d.slot.block.args = d.slot.block.args or {}
    d.slot.block.args[d.slot.slot] = d.stack[1]
  elseif d.target then
    for i, b in ipairs(d.stack) do table.insert(d.target.list, d.target.index + i - 1, b) end
    if d.target.above then
      for _, s in ipairs(self.program.scripts) do
        if s.blocks == d.target.list then s.y = s.y - d.height end
      end
    end
  else
    local x, y = d.px - d.dx - a.ws.x + self.ws_x, d.py - d.dy - a.ws.y + self.ws_y
    table.insert(self.program.scripts, { x = math.floor(x), y = math.floor(y), blocks = d.stack })
  end
  self.dirty = true
end

function E:press(x, y)
  self.press_at = { x = x, y = y, moved = false }
  if self.edit then
    for _, k in ipairs(self:edit_keys()) do
      if inside(k, x, y) then self:edit_press(k.label); return end
    end
    if not inside(edit_rect(), x, y) and y < 270 - keyboard.h then self:finish_edit() end
    return
  end
  local a = self:areas()
  if a.pal and inside(a.pal, x, y) then
    for _, tab in ipairs(self:tabs()) do
      if inside(tab, x, y) then self.cat, self.pal_top = tab.id, 0; return end
    end
    local pl = self:palette_layout()
    if pl.new_var and inside(pl.new_var, x, y) then return self:ask_new_var() end
    local box = find_box(pl.boxes, x, y)
    if box then
      self:start_drag({ json.decode(json.encode(box.block)) }, x, y, box.x, box.y)
    else
      self.press_at.scroll = "pal"
    end
    return
  end
  if inside(a.ws, x, y) then
    local wx, wy = x - a.ws.x + self.ws_x, y - a.ws.y + self.ws_y
    local lay = self:layout()
    for i = #lay.slots, 1, -1 do
      if inside(lay.slots[i], wx, wy) then self.press_at.slot = lay.slots[i]; break end
    end
    local box = find_box(lay.boxes, wx, wy)
    if box then
      self.selected = box.block
      self.press_at.box = box
      self.press_at.bx, self.press_at.by = box.x - self.ws_x + a.ws.x, box.y - self.ws_y + a.ws.y
    else
      self.press_at.scroll = "ws"
    end
    return
  end
  if a.py and inside(a.py, x, y) then self.press_at.scroll = "py" end
end

function E:move(x, y)
  local p = self.press_at
  if not p then return end
  local dx, dy = x - (p.lx or p.x), y - (p.ly or p.y)
  p.lx, p.ly = x, y
  if math.abs(x - p.x) + math.abs(y - p.y) > 3 then p.moved = true end
  if self.drag then return self:update_drag(x, y) end
  if p.moved and p.box then
    p.slot = nil
    local stack = self:pick(p.box)
    p.box = nil
    self:start_drag(stack, x, y, p.bx, p.by)
  elseif p.scroll == "pal" then self.pal_top = math.max(0, self.pal_top - dy)
  elseif p.scroll == "ws" then self.ws_x, self.ws_y = self.ws_x - dx, self.ws_y - dy
  elseif p.scroll == "py" then
    self.py_top, self.py_left = math.max(0, self.py_top - dy), math.max(0, self.py_left - dx)
  end
end

function E:release(x, y)
  local p = self.press_at
  self.press_at = nil
  if self.drag then return self:drop() end
  if p and not p.moved and p.slot then self:open_field(p.slot) end
end

function E:toggle_python()
  self.show_python = not self.show_python
  self.py_top, self.py_left = 0, 0
  if self.show_python then self:python() end
end

-- Mark the block behind a VM error line (from the compiled map) or a compile error.
function E:mark_error(block)
  self.error_block = block
  if not block then return end
  for _, box in ipairs(self:layout().boxes) do
    if box.block == block then self.ws_x, self.ws_y = box.x - 20, box.y - 20 end
  end
end

-- The pointer to use: mouse/touch, or the gamepad cursor when the pad was used last.
-- p: pointer {x, y, down, pressed}; pad: {left, right, up, down, a, b} held.
function E:pointer(p, pad)
  pad = pad or {}
  if bs.last_device() == "gamepad" then
    self.pad_cursor = true
    local sp = 3
    local c = self.cursor
    if pad[1] then c.x = c.x - sp end
    if pad[2] then c.x = c.x + sp end
    if pad[3] then c.y = c.y - sp end
    if pad[4] then c.y = c.y + sp end
    c.x, c.y = math.max(0, math.min(479, c.x)), math.max(0, math.min(269, c.y))
    p = { x = c.x, y = c.y, down = pad[5], pressed = pad[5] and not self.pad_was }
    if pad[6] and self.edit then self.edit = nil end
    self.pad_was = pad[5]
  else
    self.pad_cursor = false
  end
  return p
end

function E:update(dt, p)
  if self.edit then
    for _, ch in utf8.codes(bs.text_input() or "") do
      local s = utf8.char(ch)
      if self.edit.kind ~= "num" or s:match("^[%d%.%-]$") then
        if #self.edit.value < 24 then self.edit.value = self.edit.value .. s end
      end
    end
    if bs.key_pressed("Backspace") then self:edit_press("<-") end
    if bs.key_pressed("Return") then self:finish_edit() end
    if bs.key_pressed("Escape") then self.edit = nil end
  end
  if p.pressed then self:press(p.x, p.y)
  elseif p.down then self:move(p.x, p.y)
  elseif self.press_at then self:release(p.x, p.y) end
  if self.dirty and self.show_python then self:python() end
end

return E
