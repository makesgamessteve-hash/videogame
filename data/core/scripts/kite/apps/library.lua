-- Library browser: copy sprites, sounds, instruments, songs and voxel models from the
-- built-in sample library into the current cart (all CC BY 4.0, credited automatically).
local ui = require("kite.ui")
local json = require("lib.json")
local seq = require("audio.sequencer")
local sprites = require("kite.apps.sprites")
local shop = require("net.shop")
local i18n = require("i18n")
local app = { tab = "sprites", theme = 1, selected = 1, page = 0 }
local PER_PAGE = 51 -- three columns of 17 names

local TABS = { "sprites", "sounds", "instruments", "songs", "voxels" }

local function load_json(path) return json.decode(bs.read(path) or "null") end

function app.open(c)
  sprites.open(c)
  app.cart = c
  app.index = app.index or load_json("library/sprites/index.json")
  app.sounds = app.sounds or load_json("library/sounds.json")
  app.instruments = app.instruments or load_json("library/instruments.json")
  app.voxels = app.voxels or load_json("library/voxels/index.json")
  app.songs = app.songs or {}
  if not next(app.songs) then
    for _, n in ipairs({ "boss_battle", "dungeon_walk", "space_drift", "sunny_garden", "victory" }) do
      app.songs[n] = load_json("library/songs/" .. n .. ".json")
    end
  end
  app.sheets = app.sheets or {}
end

local function theme() return app.index.themes[app.theme] end

local function sheet()
  local t = theme()
  app.sheets[t.name] = app.sheets[t.name] or bs.texture("library/sprites/" .. t.file)
  return app.sheets[t.name]
end

local function sheet_rows()
  local _, h = bs.texture_size(sheet())
  return h // 16
end

local function names()
  if app.tab == "voxels" then
    local all = {}
    for _, n in ipairs(app.voxels.models) do all[#all + 1] = n end
    for _, n in ipairs(app.voxels.animated) do all[#all + 1] = n end
    return all
  end
  return ui.sorted_keys(app[app.tab])
end

-- Copy library sprite `cell` of the current theme into the cart sheet at the selected cell.
function app.take_sprite(cell)
  if not shop.theme_unlocked(theme().name) then app.notice = i18n.t("lib.locked"); return end
  local dst, src = sprites.sheet, sheet()
  local ox, oy = (sprites.cell % 8) * 16, (sprites.cell // 8) * 16
  for y = 0, 15 do
    for x = 0, 15 do
      bs.texture_set(dst, ox + x, oy + y, bs.texture_get(src, (cell % 8) * 16 + x, (cell // 8) * 16 + y))
    end
  end
  sprites.cell = (sprites.cell + 1) % 32
  app.cart.dirty = true
end

function app.add()
  local name = names()[app.selected]
  if not name then return end
  local info = app.cart.info
  if app.tab == "sounds" then
    info.sounds = info.sounds or {}
    info.sounds[name] = app.sounds[name]
  elseif app.tab == "instruments" then
    info.instruments = info.instruments or {}
    info.instruments[name] = app.instruments[name]
  elseif app.tab == "songs" then
    info.songs = info.songs or {}
    info.instruments = info.instruments or {}
    info.songs[name] = app.songs[name]
    for _, t in ipairs(app.songs[name].tracks) do info.instruments[t.instrument] = app.instruments[t.instrument] end
  else
    info.voxels = info.voxels or {}
    info.voxels[#info.voxels + 1] = name
  end
  app.cart.dirty = true
end

function app.preview()
  local name = names()[app.selected]
  if app.tab == "sounds" then
    local s = app.sounds[name]
    bs.tone({ wave = s.wave, freq = s.freq, dur = s.dur, vol = s.vol, slide = s.slide, a = s.a, d = s.d, s = s.s, r = s.r })
  elseif app.tab == "instruments" then
    seq.note(app.instruments[name], 60, 0.4)
  elseif app.tab == "songs" then
    app.player = app.player == nil and seq.new(app.songs[name], app.instruments) or nil
  end
end

local function buttons()
  local b = {}
  for i, t in ipairs(TABS) do b[#b + 1] = { x = 4 + (i - 1) * 92, y = 22, w = 88, h = 14, label = t, tab = t } end
  local pages = app.tab == "sprites" and math.ceil(sheet_rows() / 4) or math.max(1, math.ceil(#names() / PER_PAGE))
  local function page(d) return function() app.page = (app.page + d) % pages end end
  if app.tab == "sprites" then
    b[#b + 1] = { x = 4, y = 230, w = 40, h = 14, label = "<", fn = function() app.theme = (app.theme - 2) % #app.index.themes + 1 end }
    b[#b + 1] = { x = 48, y = 230, w = 40, h = 14, label = ">", fn = function() app.theme = app.theme % #app.index.themes + 1 end }
    b[#b + 1] = { x = 216, y = 172, w = 20, h = 14, label = "^", fn = page(-1) }
    b[#b + 1] = { x = 240, y = 172, w = 20, h = 14, label = "v", fn = page(1) }
  else
    b[#b + 1] = { x = 4, y = 230, w = 40, h = 14, label = "<", fn = page(-1) }
    b[#b + 1] = { x = 48, y = 230, w = 40, h = 14, label = ">", fn = page(1) }
    b[#b + 1] = { x = 300, y = 230, w = 60, h = 14, label = "play", fn = app.preview }
    b[#b + 1] = { x = 364, y = 230, w = 60, h = 14, label = "add", fn = app.add }
  end
  return b
end

function app.update(dt, p)
  if app.player then seq.update(app.player, dt) end
  if not p.pressed then return end
  local b = ui.hit(buttons(), p.x, p.y)
  if b then
    if b.tab then app.tab, app.selected, app.player, app.page = b.tab, 1, nil, 0 else b.fn() end
    return
  end
  if app.tab == "sprites" then
    if ui.inside({ x = 4, y = 40, w = 256, h = 128 }, p.x, p.y) then
      app.take_sprite(math.floor((p.x - 4) / 32) + math.floor((p.y - 40) / 32) * 8 + app.page * 32)
    end
  elseif p.y >= 40 and p.y < 228 then
    local i = math.floor((p.y - 40) / 11) + 1 + math.floor((p.x - 4) / 150) * 17 + app.page * PER_PAGE
    if names()[i] then app.selected = i end
  end
end

function app.draw(cv)
  for _, b in ipairs(buttons()) do ui.button(cv, b, b.tab == app.tab) end
  if app.tab == "sprites" then
    cv:fill(4, 40, 256, 128, 0x303848FF)
    cv:blit(sheet(), 0, app.page * 64, 128, 64, 4, 40, false, 2)
    cv:text(string.format("%d/%d", app.page + 1, math.ceil(sheet_rows() / 4)), 176, 175, ui.DIM)
    local locked = not shop.theme_unlocked(theme().name)
    cv:text(theme().name .. (locked and "  [" .. i18n.t("lib.locked") .. "]" or "  -> #" .. sprites.cell), 96, 233,
            locked and 0xFF77A8FF or ui.TEXT)
    cv:blit(sprites.sheet, 0, 0, 128, 64, 280, 40, false, 1)
    if app.notice then cv:text(app.notice, 4, 176, 0xFF77A8FF) end
    return
  end
  local list = names()
  local first = app.page * PER_PAGE
  for col = 0, 2 do
    local part = {}
    for i = 1, 17 do part[i] = list[first + col * 17 + i] end
    ui.list(cv, 4 + col * 150, 40, 146, part, app.selected - first - col * 17)
  end
  cv:text(string.format("%d/%d", app.page + 1, math.max(1, math.ceil(#list / PER_PAGE))), 96, 233, ui.DIM)
end

return app
