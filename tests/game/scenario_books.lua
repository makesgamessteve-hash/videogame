-- Open the bookshelf, read a book, search for a word, and try a code example on the KITE-16.
local T = require("lib")

return function()
  local game = require("main")
  local reader = require("books.reader")
  local kos = require("kite.os")
  require("i18n").set("en")
  game.player.x, game.player.z, game.player.yaw, game.player.pitch = 0.9, 1.2, -math.pi / 2, 0
  T.wait(2)
  T.press("E")
  T.expect(game.mode == "book", "reading")
  T.shot("book_shelf")
  reader.click(16 + 56 + 5, 60)                -- second book: KITE Python
  T.expect(reader.view == "book", "book open")
  T.press("Right")
  T.wait(1)
  T.shot("book_python")
  T.press("F")
  T.expect(reader.view == "search", "searching")
  bs.inject_text("frame")
  T.wait(2)
  T.expect(#reader.hits > 0, "found pages about frames")
  T.shot("book_search")
  local hit = reader.hits[1]
  reader.click(20, 26)                         -- open the first hit
  T.expect(reader.current == hit.book, "jumped to the hit")
  -- find a "Try it" button on any page and press it
  for b = 1, #reader.books do
    for pg = 1, #reader.books[b].pages, 2 do
      reader.current, reader.page, reader.view = b, pg, "book"
      reader.draw()
      for _, t in ipairs(reader.targets) do
        if t.code and t.code.lang == "python" then reader.click(t.x + 1, t.y + 1); break end
      end
      if reader.try then break end
    end
    if reader.try then break end
  end
  T.wait(2)
  T.expect(game.mode == "computer" and kos.cart.id == "playground", "example loaded into the KITE")
  kos.run()
  T.expect(kos.view == "run", "example runs")
  T.wait(5)
  T.shot("book_try")
end
