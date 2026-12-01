-- `bytestorm --tool cartart --out data/core/carts` draws the sprite sheet of every genre cart from its
-- art source in scripts/tools/art/<cart>.lua (which returns { cart, rows, sprites = {[cell] = sprite} }).
local lib = require("tools.art.lib")

return function(out)
  local n = 0
  for _, file in ipairs(bs.list_dir("scripts/tools/art")) do
    local name = file:match("^(.+)%.lua$")
    if name and name ~= "lib" then
      local spec = require("tools.art." .. name)
      local sheet = lib.sheet(spec.rows, spec.sprites)
      bs.mkdir(out .. "/" .. spec.cart)
      if not bs.png_write(out .. "/" .. spec.cart .. "/sprites.png", sheet) then error("could not write " .. spec.cart) end
      n = n + 1
    end
  end
  bs.log("cartart: " .. n .. " sprite sheets written to " .. out)
  return n
end
