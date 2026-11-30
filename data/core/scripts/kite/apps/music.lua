-- Music editor: a piano roll. Each song has up to four tracks; click a cell to add or remove a note.
local ui = require("kite.ui")
local seq = require("audio.sequencer")
local app = { scroll = 0, base = 48 }

local GRID = { x = 36, y = 40, cols = 32, rows = 24, cw = 12, ch = 7 }
local NOTE_NAMES = { "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B" }

function app.open(c)
  app.cart = c
  c.info.songs = c.info.songs or {}
  c.info.instruments = c.info.instruments or {}
  app.selected = app.selected or 1
  app.track = app.track or 1
  app.player = nil
end

local function names() return ui.sorted_keys(app.cart.info.songs) end
local function song() return app.cart.info.songs[names()[app.selected]] end

function app.toggle(step, pitch)
  local s = song()
  if not s then return end
  s.tracks[app.track] = s.tracks[app.track] or { instrument = "lead", notes = {} }
  local notes = s.tracks[app.track].notes
  for i, n in ipairs(notes) do
    if n[1] == step and n[2] == pitch then table.remove(notes, i); return end
  end
  notes[#notes + 1] = { step, pitch, 1 }
  seq.note(app.cart.info.instruments[s.tracks[app.track].instrument], pitch, 0.15)
end

local actions = {
  new = function()
    local n = 1
    while app.cart.info.songs["song" .. n] do n = n + 1 end
    app.cart.info.songs["song" .. n] = { bpm = 120, steps = 64, tracks = { { instrument = "lead", notes = {} } } }
    for i, k in ipairs(names()) do if k == "song" .. n then app.selected = i end end
  end,
  play = function()
    if app.player then app.player = nil; return end
    if song() then app.player = seq.new(song(), app.cart.info.instruments) end
  end,
  track = function() app.track = app.track % 4 + 1 end,
  inst = function()
    local s = song()
    if not s then return end
    s.tracks[app.track] = s.tracks[app.track] or { instrument = "lead", notes = {} }
    local list = ui.sorted_keys(app.cart.info.instruments)
    if #list == 0 then return end
    local cur = s.tracks[app.track].instrument
    local nxt = list[1]
    for i, k in ipairs(list) do if k == cur then nxt = list[i % #list + 1] end end
    s.tracks[app.track].instrument = nxt
  end,
  ["bpm-"] = function() local s = song(); if s then s.bpm = math.max(40, s.bpm - 10) end end,
  ["bpm+"] = function() local s = song(); if s then s.bpm = math.min(240, s.bpm + 10) end end,
  ["<"] = function() app.scroll = math.max(0, app.scroll - 16) end,
  [">"] = function() local s = song(); app.scroll = math.min((s and s.steps or 64) - GRID.cols, app.scroll + 16) end,
  next = function() app.selected = app.selected % math.max(1, #names()) + 1 end,
}

local function buttons()
  local b, labels = {}, { "new", "next", "play", "track", "inst", "bpm-", "bpm+", "<", ">" }
  for i, k in ipairs(labels) do b[#b + 1] = { x = 4 + (i - 1) * 52, y = 22, w = 48, h = 14, label = k } end
  return b
end

function app.update(dt, p)
  if app.player then seq.update(app.player, dt) end
  if bs.key_pressed("Up") then app.base = math.min(96, app.base + 12) end
  if bs.key_pressed("Down") then app.base = math.max(24, app.base - 12) end
  if not p.pressed then return end
  local b = ui.hit(buttons(), p.x, p.y)
  if b then actions[b.label](); app.cart.dirty = true; return end
  if ui.inside({ x = GRID.x, y = GRID.y, w = GRID.cols * GRID.cw, h = GRID.rows * GRID.ch }, p.x, p.y) then
    local step = math.floor((p.x - GRID.x) / GRID.cw) + app.scroll
    local pitch = app.base + GRID.rows - 1 - math.floor((p.y - GRID.y) / GRID.ch)
    app.toggle(step, pitch)
    app.cart.dirty = true
  end
end

function app.draw(cv)
  for _, b in ipairs(buttons()) do ui.button(cv, b, (b.label == "play" and app.player ~= nil)) end
  local s = song()
  for r = 0, GRID.rows - 1 do
    local pitch = app.base + GRID.rows - 1 - r
    local black = NOTE_NAMES[pitch % 12 + 1]:find("#")
    local y = GRID.y + r * GRID.ch
    cv:fill(GRID.x, y, GRID.cols * GRID.cw, GRID.ch - 1, black and 0x182030FF or 0x222C40FF)
    if pitch % 12 == 0 then cv:text("C" .. (pitch // 12 - 1), 4, y - 1, ui.DIM) end
  end
  for c = 0, GRID.cols - 1, 4 do cv:fill(GRID.x + c * GRID.cw, GRID.y, 1, GRID.rows * GRID.ch, 0x3A4660FF) end
  if not s then return end
  for t, track in ipairs(s.tracks) do
    local color = t == app.track and ui.ACCENT or 0x506080FF
    for _, n in ipairs(track.notes) do
      local col, row = n[1] - app.scroll, app.base + GRID.rows - 1 - n[2]
      if col >= 0 and col < GRID.cols and row >= 0 and row < GRID.rows then
        cv:fill(GRID.x + col * GRID.cw + 1, GRID.y + row * GRID.ch, n[3] * GRID.cw - 2, GRID.ch - 1, color)
      end
    end
  end
  if app.player then
    local col = app.player.step % s.steps - app.scroll
    if col >= 0 and col < GRID.cols then cv:fill(GRID.x + col * GRID.cw, GRID.y, 2, GRID.rows * GRID.ch, 0xFFFFFFFF) end
  end
  local tr = s.tracks[app.track]
  cv:text(string.format("%s  track %d: %s  %d bpm", names()[app.selected], app.track, tr and tr.instrument or "-", s.bpm),
          4, 214, ui.TEXT)
end

return app
