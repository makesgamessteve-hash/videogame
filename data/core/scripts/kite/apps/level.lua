-- Level editor: paint tiles and things (the characters from cart.json) onto a level's rows.
local ui = require("kite.ui")
local sprites = require("kite.apps.sprites")
local app = { scroll_x = 0, scroll_y = 0 }

local VIEW = { x = 4, y = 22, w = 352, h = 208 }  -- 22 x 13 tiles of 16 pixels

function app.open(c)
  sprites.open(c)
  app.cart = c
  c.info.levels = c.info.levels or {}
  app.level = app.level or 1
  app.brush = app.brush or "#"
  app.message = nil
end

local function chars()
  local list = {}
  for _, src in ipairs({ app.cart.info.tiles or {}, app.cart.info.things or {} }) do
    for _, k in ipairs(ui.sorted_keys(src)) do list[#list + 1] = { ch = k, sprite = src[k].sprite or 0 } end
  end
  return list
end

local function rows()
  local name = app.cart.info.levels[app.level]
  return name and app.cart.levels[name] and app.cart.levels[name].rows
end

function app.new_level()
  local n = #app.cart.info.levels + 1
  local name = "level" .. n
  local r = { string.rep("#", 20) }
  for i = 2, 9 do r[i] = "#" .. string.rep(".", 18) .. "#" end
  r[2] = "#P" .. string.rep(".", 17) .. "#"
  r[9] = "#" .. string.rep(".", 17) .. "X#"
  r[10] = string.rep("#", 20)
  app.cart.levels[name] = { title = "Level " .. n, rows = r }
  app.cart.info.levels[n] = name
  app.level = n
  app.cart.dirty = true
end

function app.paint(tx, ty)
  local r = rows()
  if not r or ty < 0 or ty >= #r or tx < 0 or tx >= #r[ty + 1] then return end
  local line = r[ty + 1]
  r[ty + 1] = line:sub(1, tx) .. app.brush .. line:sub(tx + 2)
  app.cart.dirty = true
end

local function buttons()
  return { { x = 364, y = 210, w = 54, h = 14, label = "new", fn = app.new_level },
           { x = 422, y = 210, w = 54, h = 14, label = "3D", fn = function() app.message = "peek" end },
           { x = 364, y = 192, w = 54, h = 14, label = "<", fn = function() app.level = math.max(1, app.level - 1) end },
           { x = 422, y = 192, w = 54, h = 14, label = ">", fn = function() app.level = math.min(#app.cart.info.levels, app.level + 1) end } }
end

function app.update(dt, p)
  if bs.key_pressed("Right") then app.scroll_x = app.scroll_x + 4 end
  if bs.key_pressed("Left") then app.scroll_x = math.max(0, app.scroll_x - 4) end
  if bs.key_pressed("Down") then app.scroll_y = app.scroll_y + 4 end
  if bs.key_pressed("Up") then app.scroll_y = math.max(0, app.scroll_y - 4) end
  if p.down and ui.inside(VIEW, p.x, p.y) then
    app.paint(math.floor((p.x - VIEW.x) / 16) + app.scroll_x, math.floor((p.y - VIEW.y) / 16) + app.scroll_y)
  end
  if not p.pressed then return end
  for i, c in ipairs(chars()) do
    if ui.inside({ x = 364 + ((i - 1) % 6) * 19, y = 24 + ((i - 1) // 6) * 19, w = 18, h = 18 }, p.x, p.y) then app.brush = c.ch end
  end
  local b = ui.hit(buttons(), p.x, p.y)
  if b then b.fn() end
end

function app.draw(cv)
  cv:fill(VIEW.x, VIEW.y, VIEW.w, VIEW.h, 0x000000FF)
  local r = rows()
  local lookup = {}
  for _, c in ipairs(chars()) do lookup[c.ch] = c.sprite end
  local floor = (app.cart.info.tiles or {})["."]
  if r then
    for ty = 0, 12 do
      local line = r[ty + 1 + app.scroll_y]
      if not line then break end
      for tx = 0, 21 do
        local ch = line:sub(tx + 1 + app.scroll_x, tx + 1 + app.scroll_x)
        if ch == "" then break end
        local x, y = VIEW.x + tx * 16, VIEW.y + ty * 16
        if floor then cv:blit(sprites.sheet, (floor.sprite % 8) * 16, (floor.sprite // 8) * 16, 16, 16, x, y) end
        local s = lookup[ch]
        if s then cv:blit(sprites.sheet, (s % 8) * 16, (s // 8) * 16, 16, 16, x, y) end
      end
    end
    cv:text((app.cart.info.levels[app.level] or "") .. " " .. app.level .. "/" .. #app.cart.info.levels, 364, 178, ui.TEXT)
  end
  for i, c in ipairs(chars()) do
    local x, y = 364 + ((i - 1) % 6) * 19, 24 + ((i - 1) // 6) * 19
    cv:blit(sprites.sheet, (c.sprite % 8) * 16, (c.sprite // 8) * 16, 16, 16, x + 1, y + 1)
    if c.ch == app.brush then cv:rect(x, y, 18, 18, ui.ACCENT) end
  end
  for _, b in ipairs(buttons()) do ui.button(cv, b) end
end

return app
