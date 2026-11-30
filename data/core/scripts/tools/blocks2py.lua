-- `bytestorm --tool blocks2py --out DIR` writes every sample Blocks cart as Python into DIR, so the
-- CPython fidelity check can prove that what kids build with blocks is real Python.
local cart = require("kite.cart")
local compile = require("kite.blocks.compile")
local json = require("lib.json")

return function(out)
  bs.mkdir(out)
  local n = 0
  for _, entry in ipairs(cart.list()) do
    local c = cart.read(entry.id, entry.source)
    if c and c.lang == "blocks" then
      local result, key = compile.run(json.decode(c.code), c.info.title)
      if not result then error(entry.id .. ": " .. key) end
      if not bs.write_file(out .. "/" .. entry.id .. ".py", result.code) then error("could not write " .. out) end
      n = n + 1
    end
  end
  bs.log("blocks2py: " .. n .. " carts written to " .. out)
  return n
end
