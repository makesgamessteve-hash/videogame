-- `bytestorm --tool import_check --save-dir DIR` installs every .kitecart in DIR/user/imports, boots it
-- on a KITE and runs it for two seconds. CI uses it so every gallery cart really works in the game.
local share = require("kite.share")
local cart = require("kite.cart")

return function()
  local files = share.imports()
  if #files == 0 then error("import_check: no .kitecart files in imports") end
  for _, f in ipairs(files) do
    local id, err = share.import(f)
    if not id then error(f .. ": " .. err) end
    local c = assert(cart.read(id, "user"))
    local m = bs.kite_new()
    local ok, msg, line = cart.boot(m, c, c.code)
    if not ok then error(f .. ": " .. tostring(msg) .. " (line " .. tostring(line) .. ")") end
    for _ = 1, 120 do m:frame({}) end
    local st, e = m:status()
    if st == "error" then error(f .. ": " .. tostring(e)) end
  end
  bs.log("import_check: " .. #files .. " carts install and run")
  return #files
end
