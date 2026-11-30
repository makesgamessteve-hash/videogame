-- The KITE-Net shop: library packs, extra colours and decorations for the bedroom.
local progress = require("progress")

local shop = {}

shop.items = {
  { id = "palette_plus", price = 25 },
  { id = "decor_plant", price = 15 },
  { id = "decor_lamp", price = 30 },
  { id = "decor_lights", price = 25 },
}
for _, theme in ipairs({ "space", "ocean", "candy", "city", "spooky", "desert", "ice", "volcano" }) do
  shop.items[#shop.items + 1] = { id = "pack_" .. theme, price = 20, theme = theme }
end

-- Free from the start: the dungeon and forest library themes.
function shop.theme_unlocked(theme)
  return theme == "dungeon" or theme == "forest" or progress.owns("pack_" .. theme)
end

function shop.buy(item)
  local ok = progress.buy(item.id, item.price)
  if ok then require("story").event("bought") end
  return ok
end

return shop
