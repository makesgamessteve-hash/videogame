-- Sprite editor: paint 16x16 cells of the cart's sprite sheet with the KITE palette.
local ui = require("kite.ui")
local progress = require("progress")
local app = { tools = { "pen", "fill", "erase", "pick" } }

local ZOOM = { x = 8, y = 24, w = 128, h = 128 }
local SHEET = { x = 200, y = 24, w = 256, h = 128 }

function app.open(c)
  if not c.sheet then
    c.sheet = c.sprites and bs.png_decode(c.sprites) or bs.texture_new(128, 64)
  end
  app.cart, app.sheet = c, c.sheet
  app.cell = app.cell or 0
  app.color = app.color or 7
  app.tool = app.tool or "pen"
end

-- 16 colours to start with; the shop's palette upgrade unlocks all 32.
function app.colors() return progress.owns("palette_plus") and 32 or 16 end

local function origin() return (app.cell % 8) * 16, (app.cell // 8) * 16 end

function app.paint(px, py)
  local ox, oy = origin()
  local x, y = ox + px, oy + py
  if app.tool == "pick" then
    local c = bs.texture_get(app.sheet, x, y)
    for i = 0, 31 do if ui.color(i) == c then app.color = i end end
  elseif app.tool == "erase" then
    bs.texture_set(app.sheet, x, y, 0)
  elseif app.tool == "fill" then
    local from, to = bs.texture_get(app.sheet, x, y), ui.color(app.color)
    if from == to then return end
    local stack = { { px, py } }
    while #stack > 0 do
      local p = table.remove(stack)
      if p[1] >= 0 and p[1] < 16 and p[2] >= 0 and p[2] < 16 and bs.texture_get(app.sheet, ox + p[1], oy + p[2]) == from then
        bs.texture_set(app.sheet, ox + p[1], oy + p[2], to)
        stack[#stack + 1] = { p[1] + 1, p[2] }; stack[#stack + 1] = { p[1] - 1, p[2] }
        stack[#stack + 1] = { p[1], p[2] + 1 }; stack[#stack + 1] = { p[1], p[2] - 1 }
      end
    end
  else
    bs.texture_set(app.sheet, x, y, ui.color(app.color))
  end
  app.cart.dirty = true
end

function app.flip()
  local ox, oy = origin()
  for y = 0, 15 do
    for x = 0, 7 do
      local a, b = bs.texture_get(app.sheet, ox + x, oy + y), bs.texture_get(app.sheet, ox + 15 - x, oy + y)
      bs.texture_set(app.sheet, ox + x, oy + y, b)
      bs.texture_set(app.sheet, ox + 15 - x, oy + y, a)
    end
  end
  app.cart.dirty = true
end

function app.clear()
  local ox, oy = origin()
  for y = 0, 15 do for x = 0, 15 do bs.texture_set(app.sheet, ox + x, oy + y, 0) end end
  app.cart.dirty = true
end

local function tool_buttons()
  local b = {}
  for i, t in ipairs(app.tools) do b[#b + 1] = { x = 144, y = 24 + (i - 1) * 18, w = 50, h = 14, label = t, tool = t } end
  b[#b + 1] = { x = 144, y = 24 + 4 * 18, w = 50, h = 14, label = "flip", fn = app.flip }
  b[#b + 1] = { x = 144, y = 24 + 5 * 18, w = 50, h = 14, label = "clear", fn = app.clear }
  return b
end

function app.update(dt, p)
  if p.down and ui.inside(ZOOM, p.x, p.y) then
    app.paint(math.floor((p.x - ZOOM.x) / 8), math.floor((p.y - ZOOM.y) / 8))
  end
  if not p.pressed then return end
  if ui.inside(SHEET, p.x, p.y) then
    local _, h = bs.texture_size(app.sheet)
    local rows = h // 16
    local cell = math.floor((p.x - SHEET.x) / 32) + math.floor((p.y - SHEET.y) / 32) * 8
    if cell < rows * 8 then app.cell = cell end
  end
  for i = 0, app.colors() - 1 do
    if ui.inside({ x = 8 + (i % 16) * 12, y = 160 + (i // 16) * 12, w = 12, h = 12 }, p.x, p.y) then app.color = i end
  end
  local b = ui.hit(tool_buttons(), p.x, p.y)
  if b then if b.tool then app.tool = b.tool else b.fn() end end
end

function app.draw(cv)
  local ox, oy = origin()
  cv:fill(ZOOM.x, ZOOM.y, ZOOM.w, ZOOM.h, 0x303848FF)
  cv:blit(app.sheet, ox, oy, 16, 16, ZOOM.x, ZOOM.y, false, 8)
  cv:rect(ZOOM.x - 1, ZOOM.y - 1, ZOOM.w + 2, ZOOM.h + 2, ui.DIM)
  local _, h = bs.texture_size(app.sheet)
  cv:fill(SHEET.x, SHEET.y, SHEET.w, math.min(SHEET.h, h * 2), 0x303848FF)
  cv:blit(app.sheet, 0, 0, 128, math.min(64, h), SHEET.x, SHEET.y, false, 2)
  cv:rect(SHEET.x + (app.cell % 8) * 32, SHEET.y + (app.cell // 8) * 32, 32, 32, ui.ACCENT)
  for i = 0, app.colors() - 1 do
    local x, y = 8 + (i % 16) * 12, 160 + (i // 16) * 12
    cv:fill(x, y, 12, 12, ui.color(i))
    if i == app.color then cv:rect(x, y, 12, 12, 0xFFFFFFFF) end
  end
  for _, b in ipairs(tool_buttons()) do ui.button(cv, b, b.tool == app.tool) end
  cv:text("#" .. app.cell, 144, 140, ui.TEXT)
end

-- Write the painted sheet back into the cart's PNG bytes.
function app.sync(c)
  if c.sheet then c.sprites = bs.png_encode(c.sheet) end
end

return app
