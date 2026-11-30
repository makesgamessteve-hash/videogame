-- Animator: sprite animations = a list of sprite numbers played at some frames per second.
local ui = require("kite.ui")
local sprites = require("kite.apps.sprites")
local app = {}

function app.open(c)
  sprites.open(c)
  c.info.anims = c.info.anims or {}
  app.cart = c
  app.selected = app.selected or 1
end

local function names() return ui.sorted_keys(app.cart.info.anims) end
local function current() return app.cart.info.anims[names()[app.selected]] end

local actions = {
  new = function()
    local n = 1
    while app.cart.info.anims["anim" .. n] do n = n + 1 end
    app.cart.info.anims["anim" .. n] = { frames = { sprites.cell }, fps = 6 }
    for i, k in ipairs(names()) do if k == "anim" .. n then app.selected = i end end
  end,
  add = function() local a = current(); if a then a.frames[#a.frames + 1] = sprites.cell end end,
  remove = function() local a = current(); if a and #a.frames > 1 then table.remove(a.frames) end end,
  slower = function() local a = current(); if a then a.fps = math.max(1, a.fps - 1) end end,
  faster = function() local a = current(); if a then a.fps = math.min(30, a.fps + 1) end end,
  delete = function()
    local n = names()[app.selected]
    if n then app.cart.info.anims[n] = nil end
    app.selected = 1
  end,
}

local function buttons()
  local b, labels = {}, { "new", "add", "remove", "slower", "faster", "delete" }
  for i, k in ipairs(labels) do b[#b + 1] = { x = 130 + ((i - 1) % 3) * 64, y = 180 + ((i - 1) // 3) * 18, w = 60, h = 14, label = k } end
  return b
end

function app.update(dt, p)
  if not p.pressed then return end
  local b = ui.hit(buttons(), p.x, p.y)
  if b then actions[b.label](); app.cart.dirty = true; return end
  if p.x < 120 and p.y >= 24 then
    local i = math.floor((p.y - 24) / 11) + 1
    if names()[i] then app.selected = i end
  end
end

function app.draw(cv)
  ui.list(cv, 4, 24, 112, names(), app.selected)
  local a = current()
  if a then
    for i, f in ipairs(a.frames) do
      local x = 130 + ((i - 1) % 10) * 34
      local y = 24 + ((i - 1) // 10) * 34
      cv:blit(sprites.sheet, (f % 8) * 16, (f // 8) * 16, 16, 16, x, y, false, 2)
    end
    local f = a.frames[math.floor(bs.time() * a.fps) % #a.frames + 1]
    cv:fill(380, 100, 68, 68, 0x303848FF)
    cv:blit(sprites.sheet, (f % 8) * 16, (f // 8) * 16, 16, 16, 382, 102, false, 4)
    cv:text(a.fps .. " fps", 380, 172, ui.TEXT)
  end
  for _, b in ipairs(buttons()) do ui.button(cv, b) end
end

return app
