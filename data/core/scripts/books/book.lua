-- Books: a small Markdown subset turned into pages for the in-room reader, plus full-text search.
-- Format: "# Title", "## Chapter" (starts a new page), paragraphs, "- " bullets, and fenced
-- code blocks ```python / ```asm (a "Try it" button loads them into the KITE-16).
local book = { WIDTH = 27, LINES = 21 }

-- Lowercase that also folds German umlauts, so "GRÖSSE" finds "größe".
local FOLD = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" }
function book.fold(s)
  return (s:lower():gsub("[\xC3][\x84\x96\x9C]", FOLD))
end

local function wrap(text, width, out, indent)
  indent = indent or ""
  local line = ""
  for word in text:gmatch("%S+") do
    if utf8.len(line .. " " .. word) and utf8.len(line) + utf8.len(word) + 1 > width and line ~= "" then
      out[#out + 1] = { kind = "text", text = line }
      line = indent .. word
    else
      line = line == "" and word or line .. " " .. word
    end
  end
  if line ~= "" then out[#out + 1] = { kind = "text", text = line } end
end

-- Parse source text into {title, lines = {...}} where each line is {kind, text, code?}.
function book.parse(src)
  local b = { title = "?", lines = {}, codes = {} }
  local para, code = {}, nil
  local function flush()
    if #para > 0 then
      wrap(table.concat(para, " "):gsub("%*%*", ""), book.WIDTH, b.lines)
      b.lines[#b.lines + 1] = { kind = "blank" }
      para = {}
    end
  end
  for raw in (src .. "\n"):gmatch("(.-)\r?\n") do
    if code then
      if raw:match("^```") then
        b.codes[#b.codes + 1] = code
        b.lines[#b.lines + 1] = { kind = "try", code = code }
        b.lines[#b.lines + 1] = { kind = "blank" }
        code = nil
      else
        code.text = code.text .. raw .. "\n"
        b.lines[#b.lines + 1] = { kind = "code", text = raw }
      end
    elseif raw:match("^```") then
      flush()
      code = { lang = raw:match("^```(%S*)") , text = "" }
    elseif raw:match("^# ") then
      flush()
      b.title = raw:sub(3)
    elseif raw:match("^## ") then
      flush()
      b.lines[#b.lines + 1] = { kind = "chapter", text = raw:sub(4) }
    elseif raw:match("^%- ") then
      flush()
      wrap("* " .. raw:sub(3), book.WIDTH, b.lines, "  ")
    elseif raw:match("^%s*$") then
      flush()
    else
      para[#para + 1] = raw
    end
  end
  flush()
  return b
end

-- Split lines into pages; chapters always start on a new page.
function book.paginate(b)
  local pages, page = {}, {}
  for _, l in ipairs(b.lines) do
    if (l.kind == "chapter" and #page > 0) or #page >= book.LINES then
      pages[#pages + 1] = page
      page = {}
    end
    if not (l.kind == "blank" and #page == 0) then page[#page + 1] = l end
  end
  if #page > 0 then pages[#pages + 1] = page end
  b.pages = pages
  return pages
end

-- Search every page of every book; returns {book = i, page = p, score = n} best first.
function book.search(books, query)
  local words = {}
  for w in book.fold(query):gmatch("[%w\xC3-\xFF\x80-\xBF_]+") do words[#words + 1] = w end
  local hits = {}
  if #words == 0 then return hits end
  for bi, b in ipairs(books) do
    for pi, page in ipairs(b.pages) do
      local text = {}
      for _, l in ipairs(page) do text[#text + 1] = l.text or "" end
      local hay = book.fold(table.concat(text, " "))
      local score = 0
      for _, w in ipairs(words) do
        local n = select(2, hay:gsub(w:gsub("%p", "%%%0"), ""))
        if n == 0 then score = 0; break end
        score = score + n
      end
      if score > 0 then hits[#hits + 1] = { book = bi, page = pi, score = score } end
    end
  end
  table.sort(hits, function(a, b) return a.score > b.score or (a.score == b.score and (a.book * 1000 + a.page) < (b.book * 1000 + b.page)) end)
  return hits
end

-- All books of a language, in file name order.
function book.load_all(lang)
  local out = {}
  for _, name in ipairs(bs.list_dir("books/" .. lang)) do
    if name:match("%.md$") then
      local b = book.parse(bs.read("books/" .. lang .. "/" .. name))
      b.file = name
      book.paginate(b)
      out[#out + 1] = b
    end
  end
  return out
end

return book
