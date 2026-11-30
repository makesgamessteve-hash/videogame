-- Voxel editor: build 3D models (up to 32x32x32) one layer at a time. The left grid is the current
-- layer seen from above; the right shows the whole model, which can be turned. Models can have
-- several frames (animation) and can be pressed out of a sprite ("extrude").
local ui = require("kite.ui")
local voxfile = require("kite.voxfile")
local sprites = require("kite.apps.sprites")
local app = { tool = "paint", color = 8, layer = 0, frame = 1, turn = 0, mirror = false, playing = false }

local GRID = { x = 4, y = 24, w = 192, h = 192 }
local VIEW = { x = 200, y = 24, w = 176, h = 176 }
local SIZES = { 8, 16, 24, 32 }

function app.open(c)
  sprites.open(c)
  app.cart = c
  c.info.voxels = c.info.voxels or {}
  c.voxel_files = c.voxel_files or {}
  app.models = {}
  app.index = math.min(app.index or 1, math.max(1, #c.info.voxels))
  if #c.info.voxels == 0 then app.new_model() end
  app.load()
  app.message = nil
end

function app.name() return app.cart.info.voxels[app.index] end

function app.load()
  local name = app.name()
  if not app.models[name] then
    local m = app.cart.voxel_files[name] and voxfile.parse(app.cart.voxel_files[name])
    app.models[name] = m or voxfile.new(16)
  end
  app.model = app.models[name]
  app.frame = math.min(app.frame, #app.model.frames)
  app.layer = math.min(app.layer, app.model.size - 1)
  app.dirty_view = true
end

-- after every change: keep the cart's file up to date
local function changed()
  app.cart.voxel_files[app.name()] = voxfile.encode(app.model)
  app.cart.dirty = true
  app.dirty_view = true
end

function app.new_model()
  local list = app.cart.info.voxels
  local n = #list + 1
  while app.cart.voxel_files["model" .. n] do n = n + 1 end
  list[#list + 1] = "model" .. n
  app.index = #list
  app.models[list[#list]] = voxfile.new(16)
  app.model = app.models[list[#list]]
  app.frame, app.layer = 1, 0
  changed()
end

local function key(x, y, z) return x + app.model.size * (y + app.model.size * z) end
local function cells() return app.model.frames[app.frame] end

function app.set(x, y, color)
  local n = app.model.size
  if x < 0 or y < 0 or x >= n or y >= n then return end
  local targets = { x }
  if app.mirror then targets[2] = n - 1 - x end
  for _, tx in ipairs(targets) do cells()[key(tx, y, app.layer)] = color end
end

-- flood fill within the current layer
function app.fill(x, y, color)
  local n, c = app.model.size, cells()
  local from = c[key(x, y, app.layer)]
  if from == color then return end
  local stack, seen = { { x, y } }, {}
  while #stack > 0 do
    local p = table.remove(stack)
    local k = key(p[1], p[2], app.layer)
    if p[1] >= 0 and p[2] >= 0 and p[1] < n and p[2] < n and not seen[k] and c[k] == from then
      seen[k] = true
      c[k] = color
      stack[#stack + 1] = { p[1] + 1, p[2] }
      stack[#stack + 1] = { p[1] - 1, p[2] }
      stack[#stack + 1] = { p[1], p[2] + 1 }
      stack[#stack + 1] = { p[1], p[2] - 1 }
    end
  end
end

function app.resize()
  local m, old = app.model, app.model.size
  local i = 1
  while SIZES[i] ~= old do i = i + 1 end
  local new = SIZES[i % #SIZES + 1]
  for f, c in ipairs(m.frames) do
    local out = {}
    for k, v in pairs(c) do
      local x, y, z = k % old, (k // old) % old, k // (old * old)
      if x < new and y < new and z < new then out[x + new * (y + new * z)] = v end
    end
    m.frames[f] = out
  end
  m.size = new
  app.layer = math.min(app.layer, new - 1)
  changed()
end

function app.extrude()
  local m = app.model
  if m.size ~= 16 then
    m.size = 16
    for f = 1, #m.frames do m.frames[f] = {} end
  end
  m.frames[app.frame] = voxfile.extrude(sprites.sheet, sprites.cell)
  changed()
end

local function frame_op(op)
  local m = app.model
  if op == "add" then
    local copy = {}
    for k, v in pairs(cells()) do copy[k] = v end
    table.insert(m.frames, app.frame + 1, copy)
    app.frame = app.frame + 1
    changed()
  elseif op == "del" and #m.frames > 1 then
    table.remove(m.frames, app.frame)
    app.frame = math.min(app.frame, #m.frames)
    changed()
  elseif op == "next" then app.frame = app.frame % #m.frames + 1; app.dirty_view = true
  elseif op == "prev" then app.frame = (app.frame - 2) % #m.frames + 1; app.dirty_view = true end
end

local function buttons()
  local b = {}
  local function add(label, x, y, w, fn, active) b[#b + 1] = { x = x, y = y, w = w, h = 12, label = label, fn = fn, active = active } end
  local col = 382
  for i, t in ipairs({ "paint", "erase", "fill" }) do add(t, col + ((i - 1) % 2) * 48, 108 + ((i - 1) // 2) * 14, 46, function() app.tool = t end, app.tool == t) end
  add("mirror", col + 48, 122, 46, function() app.mirror = not app.mirror end, app.mirror)
  add("z-", col, 140, 22, function() app.layer = math.max(0, app.layer - 1) end)
  add("z+", col + 24, 140, 22, function() app.layer = math.min(app.model.size - 1, app.layer + 1) end)
  add("turn", col + 48, 140, 46, function() app.turn = (app.turn + 1) % 4; app.dirty_view = true end)
  add("<f", col, 158, 22, function() frame_op("prev") end)
  add("f>", col + 24, 158, 22, function() frame_op("next") end)
  add("+f", col + 48, 158, 22, function() frame_op("add") end)
  add("-f", col + 72, 158, 22, function() frame_op("del") end)
  add("play", col, 174, 46, function() app.playing = not app.playing end, app.playing)
  add("size", col + 48, 174, 46, app.resize)
  add("<m", col, 190, 22, function() app.index = (app.index - 2) % #app.cart.info.voxels + 1; app.load() end)
  add("m>", col + 24, 190, 22, function() app.index = app.index % #app.cart.info.voxels + 1; app.load() end)
  add("new", col + 48, 190, 46, app.new_model)
  add("extrude", col, 206, 94, app.extrude)
  return b
end

local function cell_size() return math.floor(GRID.w / app.model.size) end

function app.update(dt, p)
  if app.playing then
    app.anim = (app.anim or 0) + dt
    if app.anim >= 0.25 then app.anim = 0; frame_op("next") end
  end
  if bs.key_pressed("PageUp") then app.layer = math.min(app.model.size - 1, app.layer + 1) end
  if bs.key_pressed("PageDown") then app.layer = math.max(0, app.layer - 1) end
  if p.pressed then
    local b = ui.hit(buttons(), p.x, p.y)
    if b then b.fn(); return end
    for i = 0, 31 do
      local r = { x = 382 + (i % 4) * 24, y = 24 + (i // 4) * 10, w = 22, h = 9 }
      if ui.inside(r, p.x, p.y) then app.color = i; return end
    end
  end
  if p.down and ui.inside(GRID, p.x, p.y) then
    local s = cell_size()
    local x, y = (p.x - GRID.x) // s, (p.y - GRID.y) // s
    if app.tool == "fill" then
      if p.pressed then app.fill(x, y, app.color); changed() end
    else
      app.set(x, y, app.tool == "paint" and app.color or nil)
      changed()
    end
  end
end

local function shade(rgb, f)
  local r, g, b = (rgb >> 16 & 255) * f, (rgb >> 8 & 255) * f, (rgb & 255) * f
  return (math.min(255, r // 1) << 24) | (math.min(255, g // 1) << 16) | (math.min(255, b // 1) << 8) | 255
end

-- isometric picture of the current frame (only redrawn after changes)
function app.render_view()
  app.view_tex = app.view_tex or bs.texture_new(VIEW.w, VIEW.h)
  local t, n = app.view_tex, app.model.size
  t:clear(0x151C30FF)
  local s = math.max(1, math.floor(VIEW.w / (2.2 * n)))
  local list = {}
  for k, c in pairs(cells()) do
    local x, y, z = k % n, (k // n) % n, k // (n * n)
    for _ = 1, app.turn do x, y = n - 1 - y, x end
    list[#list + 1] = { x, y, z, c }
  end
  table.sort(list, function(a, b)
    if a[1] + a[2] ~= b[1] + b[2] then return a[1] + a[2] < b[1] + b[2] end
    return a[3] < b[3]
  end)
  local cx, cy = VIEW.w // 2, VIEW.h // 2 + n * s // 2
  for _, v in ipairs(list) do
    local sx = cx + (v[1] - v[2]) * s
    local sy = cy + (v[1] + v[2]) * s // 2 - v[3] * s
    local rgb = ui.palette[v[4] + 1]
    t:fill(sx - s, sy - s, 2 * s, 2 * s, shade(rgb, 0.7))
    t:fill(sx - s, sy - s, 2 * s, math.max(1, s // 2 + 1), shade(rgb, 1.15))
  end
  app.dirty_view = false
end

function app.draw(cv)
  local n, s = app.model.size, cell_size()
  cv:fill(GRID.x, GRID.y, n * s, n * s, 0x101828FF)
  local c = cells()
  for y = 0, n - 1 do
    for x = 0, n - 1 do
      local v = c[key(x, y, app.layer)]
      local below = app.layer > 0 and c[key(x, y, app.layer - 1)]
      if v then cv:fill(GRID.x + x * s, GRID.y + y * s, s - 1, s - 1, ui.color(v))
      elseif below then cv:fill(GRID.x + x * s + s // 3, GRID.y + y * s + s // 3, math.max(1, s // 3), math.max(1, s // 3), 0x3A4560FF)
      else cv:pset(GRID.x + x * s, GRID.y + y * s, 0x2A3550FF) end
    end
  end
  if app.mirror then cv:fill(GRID.x + n * s // 2, GRID.y, 1, n * s, ui.ACCENT) end
  if app.dirty_view or not app.view_tex then app.render_view() end
  cv:blit(app.view_tex, 0, 0, VIEW.w, VIEW.h, VIEW.x, VIEW.y, false, 1)
  for i = 0, 31 do
    cv:fill(382 + (i % 4) * 24, 24 + (i // 4) * 10, 22, 9, ui.color(i))
    if i == app.color then cv:rect(381 + (i % 4) * 24, 23 + (i // 4) * 10, 24, 11, 0xFFFFFFFF) end
  end
  for _, b in ipairs(buttons()) do ui.button(cv, b, b.active) end
  cv:text(string.format("%s  %d^3  layer %d  frame %d/%d", app.name(), n, app.layer, app.frame, #app.model.frames),
          4, 222, ui.TEXT)
  cv:text("sprite #" .. sprites.cell, 200, 206, ui.DIM)
end

return app
