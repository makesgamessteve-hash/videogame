local book = require("books.book")
local reader = require("books.reader")
local cart = require("kite.cart")

describe("books (doc-tests)", function()
  it("every code example in every book compiles, runs and fits the page", function()
    local m = bs.kite_new()
    local count = 0
    for _, lang in ipairs({ "en", "de" }) do
      local books = book.load_all(lang)
      expect(#books).to_be(6)
      for _, b in ipairs(books) do
        for _, code in ipairs(b.codes) do
          for line in code.text:gmatch("[^\n]+") do
            if utf8.len(line) > book.WIDTH then error(b.file .. ": code line too long: " .. line) end
          end
          local c = { info = { title = "doc" }, levels = {}, lang = code.lang == "asm" and "asm" or "python", code = code.text }
          local ok, err, l = cart.boot(m, c)
          if not ok then error(lang .. "/" .. b.file .. ": " .. err .. " (line " .. tostring(l) .. ")\n" .. code.text) end
          for _ = 1, 5 do m:frame({}) end
          local st, e2, l2 = m:status()
          if st == "error" then error(lang .. "/" .. b.file .. ": " .. e2 .. " (line " .. l2 .. ")\n" .. code.text) end
          count = count + 1
        end
      end
    end
    expect(count > 30).to_be(true)
  end)

  it("both languages have the same books with the same number of examples", function()
    local en, de = book.load_all("en"), book.load_all("de")
    for i = 1, #en do expect(#de[i].codes).to_be(#en[i].codes) end
  end)
end)

describe("book format", function()
  it("parses, paginates and folds umlauts", function()
    local b = book.parse("# T\nintro text\n\n## One\n- a bullet that is long enough to wrap around the line\n\n```python\nprint(1)\n```\n\n" ..
                         string.rep("word ", 400) .. "\n## Two\n**bold** text\n```asm\nHALT")
    book.paginate(b)
    expect(b.title).to_be("T")
    expect(#b.codes).to_be(1)               -- the unterminated block is dropped
    expect(#b.pages > 3).to_be(true)
    expect(b.pages[#b.pages][1].kind).to_be("chapter")
    expect(book.fold("GRÖSSE Äpfel ÜBER")).to_be("grösse äpfel über")
    local hits = book.search({ b }, "WORD")
    expect(#hits > 0).to_be(true)
    expect(#book.search({ b }, "")).to_be(0)
    expect(#book.search({ b }, "word zebra")).to_be(0)
    expect(#book.search({ b }, "word.") > 0).to_be(true)
  end)
end)

describe("reader", function()
  local function key(k) bs.inject_key(k, true); reader.update({}); bs.inject_key(k, false); bs.input_end_step() end

  it("browses, searches and offers examples", function()
    reader.open("de")
    reader.draw()
    expect(reader.view).to_be("shelf")
    reader.click(17, 50)
    expect(reader.view).to_be("book")
    reader.draw()
    key("Right"); key("PageDown"); key("Left"); key("PageUp")
    reader.click(400, 100)                       -- right half turns forward
    reader.click(10, 100)                        -- left half turns back
    key("F3")
    expect(reader.view).to_be("search")
    bs.inject_text("größe")
    reader.update({})
    bs.input_end_step()
    reader.draw()
    bs.inject_text("x")
    reader.update({})
    bs.input_end_step()
    key("Backspace")
    reader.query = "zzzz"
    reader.update({})
    reader.draw()                               -- "nothing found"
    reader.query = "farbe"
    reader.update({})
    reader.draw()
    reader.update({ pressed = true, x = 20, y = 27 })
    expect(reader.view).to_be("book")
    reader.draw()
    for _, t in ipairs(reader.targets) do if t.code then reader.click(t.x, t.y) end end
    key("Escape")
    expect(reader.view).to_be("shelf")
    key("F")
    expect(reader.view).to_be("search")
    key("Escape")
    expect(reader.click(1, 1)).to_be(false)
    key("Escape")
    expect(reader.closed).to_be(true)
  end)
end)
