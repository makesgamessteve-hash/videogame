-- The KITE code editor: a small text editor with syntax colours, auto-indent and key repeat.
local editor = {}
editor.__index = editor

local KEYWORDS = {
  python = {"def", "if", "elif", "else", "while", "for", "in", "return", "and", "or", "not", "True", "False",
            "None", "break", "continue", "pass", "global", "import", "from", "is"},
  asm = {"MOV", "ADD", "SUB", "MUL", "DIV", "IDIV", "MOD", "POW", "JMP", "JZ", "JNZ", "JEQ", "JNE", "JLT", "JLE",
         "JGT", "JGE", "SYS", "CALL", "LOAD", "STORE", "PUSH", "POP", "JSR", "RTS", "FRAME", "HALT", "NOT", "NEG",
         "LEN", "EQ", "NE", "LT", "LE", "GT", "GE", "NOP", "GETI", "SETI", "NEWLIST", "LOADK"},
  c = {"int", "float", "double", "char", "bool", "void", "struct", "enum", "typedef", "const", "if", "else", "while",
       "for", "do", "return", "break", "continue", "switch", "case", "default", "true", "false", "NULL", "include",
       "define", "unsigned", "extern"},
  scheme = {"define", "lambda", "if", "cond", "else", "let", "letrec", "begin", "set", "quote", "and", "or", "when",
            "unless", "case", "not"},
  haskell = {"module", "import", "where", "let", "in", "if", "then", "else", "case", "of", "data", "type", "deriving",
             "otherwise", "infixl", "infixr", "infix"},
}
local COMMENT = { asm = ";", scheme = ";", c = "//", haskell = "--" }
local KW = {}
for lang, list in pairs(KEYWORDS) do
  KW[lang] = {}
  for _, k in ipairs(list) do KW[lang][k] = true end
end

editor.colors = {
  text = 0xE8E8E8FF, keyword = 0xFF77A8FF, string = 0xFFEC27FF, number = 0x29ADFFFF,
  comment = 0x7E8C99FF, gutter = 0x5F6A7AFF, cursor = 0xFFFFFFFF, error = 0x7E2553FF,
}

function editor.new(text, lang)
  local e = setmetatable({ lines = {}, row = 1, col = 1, top = 1, lang = lang or "python",
                           held = {}, error_line = nil, dirty = false }, editor)
  e:set_text(text or "")
  return e
end

function editor:set_text(text)
  self.lines = {}
  for line in (text .. "\n"):gmatch("(.-)\r?\n") do self.lines[#self.lines + 1] = line end
  if #self.lines == 0 then self.lines[1] = "" end
  self.row, self.col, self.top, self.dirty = 1, 1, 1, false
end

function editor:text()
  return table.concat(self.lines, "\n") .. "\n"
end

local function clamp_col(self)
  self.col = math.max(1, math.min(self.col, #self.lines[self.row] + 1))
end

function editor:insert(s)
  for ch in s:gmatch(utf8.charpattern) do
    if ch == "\n" then
      self:newline()
    else
      local l = self.lines[self.row]
      self.lines[self.row] = l:sub(1, self.col - 1) .. ch .. l:sub(self.col)
      self.col = self.col + #ch
    end
  end
  self.dirty = true
end

function editor:newline()
  local l = self.lines[self.row]
  local indent = l:match("^( *)")
  if self.lang == "python" and l:sub(1, self.col - 1):match(":%s*$") then indent = indent .. "    " end
  self.lines[self.row] = l:sub(1, self.col - 1)
  table.insert(self.lines, self.row + 1, indent .. l:sub(self.col))
  self.row, self.col = self.row + 1, #indent + 1
  self.dirty = true
end

function editor:backspace()
  if self.col > 1 then
    local l = self.lines[self.row]
    local prev = l:sub(1, self.col - 1)
    local cut = 1
    if prev:match("^ +$") and #prev % 4 == 0 then cut = 4 end -- remove a whole indent step
    self.lines[self.row] = prev:sub(1, #prev - cut) .. l:sub(self.col)
    self.col = self.col - cut
  elseif self.row > 1 then
    self.col = #self.lines[self.row - 1] + 1
    self.lines[self.row - 1] = self.lines[self.row - 1] .. self.lines[self.row]
    table.remove(self.lines, self.row)
    self.row = self.row - 1
  end
  self.dirty = true
end

function editor:delete()
  local l = self.lines[self.row]
  if self.col <= #l then
    self.lines[self.row] = l:sub(1, self.col - 1) .. l:sub(self.col + 1)
  elseif self.row < #self.lines then
    self.lines[self.row] = l .. self.lines[self.row + 1]
    table.remove(self.lines, self.row + 1)
  end
  self.dirty = true
end

function editor:move(dr, dc)
  if dc ~= 0 then
    self.col = self.col + dc
    if self.col < 1 and self.row > 1 then
      self.row = self.row - 1
      self.col = #self.lines[self.row] + 1
    elseif self.col > #self.lines[self.row] + 1 and self.row < #self.lines then
      self.row, self.col = self.row + 1, 1
    end
  end
  self.row = math.max(1, math.min(#self.lines, self.row + dr))
  clamp_col(self)
end

function editor:goto_line(n)
  self.row = math.max(1, math.min(#self.lines, n))
  self.col = 1
end

-- Keys that repeat while held: first after 0.4 s, then every 0.05 s.
local REPEAT = { Backspace = "backspace", Delete = "delete", Left = { 0, -1 }, Right = { 0, 1 },
                 Up = { -1, 0 }, Down = { 1, 0 }, PageUp = { -20, 0 }, PageDown = { 20, 0 } }

local function fire(self, key)
  local a = REPEAT[key]
  if type(a) == "string" then self[a](self) else self:move(a[1], a[2]) end
end

function editor:update(dt)
  local typed = bs.text_input()
  if typed ~= "" then self:insert(typed) end
  for key in pairs(REPEAT) do
    if bs.key_pressed(key) then
      fire(self, key)
      self.held[key] = -0.4
    elseif bs.key_down(key) and self.held[key] then
      self.held[key] = self.held[key] + dt
      if self.held[key] >= 0.05 then
        self.held[key] = self.held[key] - 0.05
        fire(self, key)
      end
    else
      self.held[key] = nil
    end
  end
  if bs.key_pressed("Return") then self:newline() end
  if bs.key_pressed("Tab") then self:insert("    ") end
  if bs.key_pressed("Home") then self.col = 1 end
  if bs.key_pressed("End") then self.col = #self.lines[self.row] + 1 end
end

-- Split a line into coloured pieces {text, colour}.
function editor:highlight(line)
  local out, c = {}, editor.colors
  local comment = COMMENT[self.lang] or "#"
  local i = 1
  while i <= #line do
    local ch = line:sub(i, i)
    local piece, color
    if line:sub(i, i + #comment - 1) == comment then
      piece, color = line:sub(i), c.comment
    elseif ch == '"' or ch == "'" then
      local j = line:find(ch, i + 1, true) or #line
      piece, color = line:sub(i, j), c.string
    elseif ch:match("%d") then
      piece, color = line:match("^[%x%.xX]+", i), c.number
    elseif ch:match("[%a_]") then
      piece = line:match("^[%w_]+", i)
      color = (KW[self.lang] or KW.python)[piece] and c.keyword or c.text
    else
      piece, color = ch, c.text
    end
    out[#out + 1] = { piece, color }
    i = i + #piece
  end
  return out
end

-- Draw into canvas `cv` inside the rectangle (x, y, w, h); one text row is 10 pixels.
function editor:draw(cv, x, y, w, h)
  local rows = math.floor(h / 10)
  if self.row < self.top then self.top = self.row end
  if self.row >= self.top + rows then self.top = self.row - rows + 1 end
  local cols = math.floor((w - 32) / 8)
  for r = 0, rows - 1 do
    local n = self.top + r
    local line = self.lines[n]
    if not line then break end
    local ly = y + r * 10
    if n == self.error_line then cv:fill(x, ly - 1, w, 10, editor.colors.error) end
    cv:text(string.format("%3d", n), x, ly, editor.colors.gutter)
    local cx = x + 32
    for _, p in ipairs(self:highlight(line)) do
      local room = cols - (cx - x - 32) // 8
      if room <= 0 then break end
      cv:text(p[1]:sub(1, room), cx, ly, p[2])
      cx = cx + #p[1] * 8
    end
    if n == self.row and (bs.frames() // 30) % 2 == 0 then
      cv:fill(x + 32 + (self.col - 1) * 8, ly - 1, 2, 9, editor.colors.cursor)
    end
  end
end

-- Mouse/touch: put the cursor where the point is.
function editor:click(px, py, x, y)
  self.row = math.max(1, math.min(#self.lines, self.top + math.floor((py - y) / 10)))
  self.col = math.floor((px - x - 32) / 8) + 1
  clamp_col(self)
end

return editor
