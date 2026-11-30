-- Music editor: a piano roll (click a cell to add or remove a note) and a tracker view (rows are
-- steps, columns are tracks; keys Z..M enter notes). Each song has up to eight tracks.
local ui = require("kite.ui")
local seq = require("audio.sequencer")
local app = { scroll = 0, base = 48 }

local GRID = { x = 36, y = 40, cols = 32, rows = 24, cw = 12, ch = 7 }
local TRACKS = 8
local TRACKER = { x = 36, y = 40, rows = 16, rh = 10, cw = 54 }
local KEYS = { "Z", "S", "X", "D", "C", "V", "G", "B", "H", "N", "J", "M" }
local NOTE_NAMES = { "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B" }

function app.open(c)
  app.cart = c
  c.info.songs = c.info.songs or {}
  c.info.instruments = c.info.instruments or {}
  app.selected = app.selected or 1
  app.track = app.track or 1
  app.cur = app.cur or 0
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
  track = function() app.track = app.track % TRACKS + 1 end,
  view = function() app.tracker = not app.tracker end,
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
  labels[#labels + 1] = "view"
  for i, k in ipairs(labels) do b[#b + 1] = { x = 4 + (i - 1) * 47, y = 22, w = 44, h = 14, label = k } end
  return b
end

-- tracker: the note of one track at one step (first one if there are several)
function app.note_at(track, step)
  local s = song()
  local tr = s and s.tracks[track]
  if not tr then return nil end
  for i, n in ipairs(tr.notes) do if n[1] == step then return n, i end end
end

-- tracker: set (or clear with pitch nil) the note at the cursor
function app.set_note(pitch)
  local s = song()
  if not s then return end
  s.tracks[app.track] = s.tracks[app.track] or { instrument = "lead", notes = {} }
  local _, i = app.note_at(app.track, app.cur)
  if i then table.remove(s.tracks[app.track].notes, i) end
  if pitch then
    table.insert(s.tracks[app.track].notes, { app.cur, pitch, 1 })
    seq.note(app.cart.info.instruments[s.tracks[app.track].instrument], pitch, 0.15)
  end
  app.cart.dirty = true
end

local function tracker_keys()
  local s = song()
  if not s then return end
  if bs.key_pressed("Down") then app.cur = math.min(s.steps - 1, app.cur + 1) end
  if bs.key_pressed("Up") then app.cur = math.max(0, app.cur - 1) end
  if bs.key_pressed("Right") then app.track = app.track % TRACKS + 1 end
  if bs.key_pressed("Left") then app.track = (app.track - 2) % TRACKS + 1 end
  if bs.key_pressed("Delete") or bs.key_pressed("Backspace") then app.set_note(nil) end
  for i, k in ipairs(KEYS) do if bs.key_pressed(k) then app.set_note(app.base + 12 + i - 1); app.cur = math.min(s.steps - 1, app.cur + 1) end end
  if app.cur < app.scroll then app.scroll = app.cur end
  if app.cur >= app.scroll + TRACKER.rows then app.scroll = app.cur - TRACKER.rows + 1 end
end

function app.update(dt, p)
  if app.player then seq.update(app.player, dt) end
  if app.tracker then
    tracker_keys()
    if p.pressed then
      local b = ui.hit(buttons(), p.x, p.y)
      if b then actions[b.label](); app.cart.dirty = true; return end
      if ui.inside({ x = TRACKER.x, y = TRACKER.y, w = TRACKS * TRACKER.cw, h = TRACKER.rows * TRACKER.rh }, p.x, p.y) then
        app.track = (p.x - TRACKER.x) // TRACKER.cw + 1
        app.cur = app.scroll + (p.y - TRACKER.y) // TRACKER.rh
      end
    end
    return
  end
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

local function note_name(pitch) return NOTE_NAMES[pitch % 12 + 1] .. (pitch // 12 - 1) end

local function draw_tracker(cv, s)
  for t = 1, TRACKS do
    local tr = s.tracks[t]
    cv:text(tr and tr.instrument:sub(1, 6) or "-", TRACKER.x + (t - 1) * TRACKER.cw + 2, TRACKER.y - 10,
            t == app.track and ui.ACCENT or ui.DIM)
  end
  for r = 0, TRACKER.rows - 1 do
    local step = app.scroll + r
    if step >= s.steps then break end
    local y = TRACKER.y + r * TRACKER.rh
    local playing = app.player and app.player.step % s.steps == step
    cv:text(string.format("%02d", step), 4, y + 1, step % 4 == 0 and ui.TEXT or ui.DIM)
    for t = 1, TRACKS do
      local x = TRACKER.x + (t - 1) * TRACKER.cw
      local cursor = t == app.track and step == app.cur
      cv:fill(x, y, TRACKER.cw - 2, TRACKER.rh - 1, cursor and 0x29ADFFFF or playing and 0x3A4660FF or (step % 4 == 0 and 0x222C40FF or 0x182030FF))
      local n = app.note_at(t, step)
      cv:text(n and note_name(n[2]) or "...", x + 4, y + 1, n and ui.TEXT or 0x3A4660FF)
    end
  end
end

function app.draw(cv)
  for _, b in ipairs(buttons()) do ui.button(cv, b, (b.label == "play" and app.player ~= nil) or (b.label == "view" and app.tracker)) end
  local s = song()
  if app.tracker and s then
    draw_tracker(cv, s)
    local tr = s.tracks[app.track]
    cv:text(string.format("%s  track %d: %s  %d bpm  keys Z..M, Del", names()[app.selected], app.track,
            tr and tr.instrument or "-", s.bpm), 4, 214, ui.TEXT)
    return
  end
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
