-- The book reader: pick a book from the shelf, turn pages, search all books, "Try it" on code.
local book = require("books.book")
local i18n = require("i18n")

local reader = { W = 480, H = 270 }
local PAPER, INK, CODE_BG, CODE_INK, TITLE, DIM = 0xEFE4C8FF, 0x2B2220FF, 0x1D2B53FF, 0xC2F0C8FF, 0x7E2553FF, 0x8A7A66FF
local SPINES = { 0x7E2553FF, 0x1D2B53FF, 0x008751FF, 0xAB5236FF, 0x83769CFF, 0xBE1250FF, 0x065AB5FF, 0x742F29FF }

function reader.open(lang)
  reader.canvas = reader.canvas or bs.texture_new(reader.W, reader.H)
  reader.books = book.load_all(lang)
  reader.lang = lang
  reader.view = "shelf"
  reader.current, reader.page = nil, 1
  reader.query, reader.hits = "", {}
  reader.closed = false
  reader.try = nil
  reader.targets = {}
end

local function open_book(i, page)
  reader.current, reader.page, reader.view = i, page or 1, "book"
  if reader.page % 2 == 0 then reader.page = reader.page - 1 end -- spreads start on odd pages
end

local function draw_page(cv, page, x)
  local y = 26
  for _, l in ipairs(page or {}) do
    if l.kind == "chapter" then
      cv:text(l.text:sub(1, 27), x, y, TITLE)
      cv:fill(x, y + 9, #l.text * 8, 1, TITLE)
    elseif l.kind == "code" then
      cv:fill(x - 2, y - 1, 220, 10, CODE_BG)
      cv:text(l.text:sub(1, 27), x, y, CODE_INK)
    elseif l.kind == "try" then
      local label = "> " .. i18n.t("book.try")
      cv:fill(x - 2, y - 1, #label * 8 + 4, 10, 0xFFA300FF)
      cv:text(label, x, y, INK)
      reader.targets[#reader.targets + 1] = { x = x - 2, y = y - 1, w = #label * 8 + 4, h = 10, code = l.code }
    elseif l.text then
      cv:text(l.text, x, y, INK)
    end
    y = y + 10
  end
end

function reader.draw()
  local cv = reader.canvas
  reader.targets = {}
  cv:clear(0x3A2A20FF)
  if reader.view == "shelf" then
    cv:text(i18n.t("book.shelf"), 16, 10, PAPER)
    for i, b in ipairs(reader.books) do
      local x = 16 + (i - 1) * 56
      cv:fill(x, 40, 48, 150, SPINES[(i - 1) % #SPINES + 1])
      cv:rect(x, 40, 48, 150, 0xFFA300FF)
      local t = b.title
      for row = 0, 13 do
        local ch = t:sub(row * 5 + 1, row * 5 + 5)
        if ch ~= "" then cv:text(ch, x + 4, 50 + row * 10, PAPER) end
      end
      reader.targets[#reader.targets + 1] = { x = x, y = 40, w = 48, h = 150, book = i }
    end
  elseif reader.view == "search" then
    cv:text(i18n.t("book.search") .. ": " .. reader.query .. "_", 16, 10, PAPER)
    for i, h in ipairs(reader.hits) do
      if i > 20 then break end
      local b = reader.books[h.book]
      local first = b.pages[h.page][1]
      local label = string.format("%s, p.%d: %s", b.title, h.page, first and first.text or "")
      cv:text(label:sub(1, 57), 16, 26 + (i - 1) * 11, PAPER)
      reader.targets[#reader.targets + 1] = { x = 16, y = 25 + (i - 1) * 11, w = 448, h = 11, hit = h }
    end
    if #reader.hits == 0 and reader.query ~= "" then cv:text(i18n.t("book.nothing"), 16, 30, DIM) end
  else
    local b = reader.books[reader.current]
    cv:fill(8, 8, 232, 254, PAPER)
    cv:fill(240, 8, 232, 254, PAPER)
    cv:fill(239, 8, 2, 254, DIM)
    cv:text(b.title:sub(1, 27), 18, 12, DIM)
    draw_page(cv, b.pages[reader.page], 18)
    draw_page(cv, b.pages[reader.page + 1], 250)
    cv:text(tostring(reader.page), 18, 250, DIM)
    if b.pages[reader.page + 1] then cv:text(tostring(reader.page + 1), 450, 250, DIM) end
  end
  if reader.view ~= "book" then cv:text(i18n.t("book.keys"), 16, 258, PAPER) end
  return cv
end

function reader.turn(d)
  local b = reader.books[reader.current]
  reader.page = math.max(1, math.min(#b.pages - ((#b.pages - 1) % 2), reader.page + 2 * d))
end

function reader.click(x, y)
  for _, t in ipairs(reader.targets) do
    if x >= t.x and x < t.x + t.w and y >= t.y and y < t.y + t.h then
      if t.book then open_book(t.book) end
      if t.hit then open_book(t.hit.book, t.hit.page) end
      if t.code then reader.try = t.code end
      return true
    end
  end
  if reader.view == "book" then reader.turn(x < reader.W / 2 and -1 or 1); return true end
  return false
end

function reader.update(p)
  local typed = bs.text_input()
  if reader.view == "search" then
    if typed ~= "" then reader.query = reader.query .. typed end
    if bs.key_pressed("Backspace") then reader.query = reader.query:sub(1, -2):gsub("[\xC0-\xFF]$", "") end
    reader.hits = book.search(reader.books, reader.query)
  end
  if bs.key_pressed("Escape") then
    if reader.view == "shelf" then reader.closed = true else reader.view = "shelf" end
  elseif bs.key_pressed("F") and reader.view ~= "search" or bs.key_pressed("F3") then
    reader.view, reader.query, reader.hits = "search", "", {}
  elseif reader.view == "book" and (bs.key_pressed("Right") or bs.key_pressed("PageDown")) then reader.turn(1)
  elseif reader.view == "book" and (bs.key_pressed("Left") or bs.key_pressed("PageUp")) then reader.turn(-1)
  end
  if p.pressed then reader.click(p.x, p.y) end
end

return reader
