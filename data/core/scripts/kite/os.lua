-- KITE OS: what you see when you sit at the KITE-16. A desktop, the cartridge list, the code
-- editor (with an assembly view) and the game screen. Everything is drawn into one 480x270 canvas
-- that the bedroom shows full-screen or on the monitor.
local i18n = require("i18n")
local cart = require("kite.cart")
local editor = require("kite.editor")
local keyboard = require("kite.keyboard")
local seq = require("audio.sequencer")

local APPS = { art = "kite.apps.sprites", anim = "kite.apps.anim", level = "kite.apps.level",
               sound = "kite.apps.sound", music = "kite.apps.music", library = "kite.apps.library",
               net = "kite.apps.net" }

local kos = { W = 480, H = 270 }

local BG, BAR, TEXT, DIM, ACCENT, GOOD, BAD = 0x101828FF, 0x1D2B53FF, 0xE8E8E8FF, 0x7E8C99FF, 0xFFA300FF, 0x00E436FF, 0xFF004DFF

function kos.init()
  kos.screen = bs.texture_new(kos.W, kos.H)
  kos.machine = bs.kite_new()
  kos.view = "desktop"
  kos.cart, kos.editor = nil, nil
  kos.carts = {}
  kos.selected = 1
  kos.message, kos.message_color = i18n.t("os.welcome"), DIM
  kos.quit = false
  kos.asm_text, kos.asm_top = "", 1
  kos.touch = false
  kos.app, kos.app_name, kos.player = nil, nil, nil
end


local function status(msg, color)
  kos.message, kos.message_color = msg, color or DIM
end

function kos.open_app(name)
  if not kos.cart and name ~= "net" then return status(i18n.t("os.no_cart"), BAD) end
  kos.app_name, kos.app = name, require(APPS[name])
  kos.app.open(kos.cart)
  kos.view = "app"
end

-- A scratch cart for code from the books ("Try it"); it is not saved unless the player saves it.
function kos.load_playground(code, lang)
  kos.cart = { id = "playground", source = "playground", lang = lang == "asm" and "asm" or "python",
               info = { title = "Playground", language = lang }, levels = {}, code = code }
  kos.cart.code_file = kos.cart.lang == "asm" and "main.asm" or "main.py"
  kos.editor = editor.new(code, kos.cart.lang)
  kos.view = "editor"
  status(i18n.t("os.welcome"))
end

local function select_cart(entry)
  local c, err = cart.read(entry.id, entry.source)
  if not c then return status(err, BAD) end
  kos.cart = c
  kos.editor = editor.new(c.code, c.lang)
  kos.view = "editor"
  status(c.info.title or c.id)
end

local function show_error(err, line, where)
  kos.view = "editor"
  if where == "kit" then
    status(i18n.t("os.kit_error", { line = line, msg = err }), BAD)
  else
    kos.editor.error_line = line
    kos.editor:goto_line(line or 1)
    status(i18n.t("os.error", { line = line, msg = err }), BAD)
  end
end

function kos.run()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  kos.editor.error_line = nil
  local ok, err, line = cart.boot(kos.machine, kos.cart, kos.editor:text())
  if not ok then return show_error(err, line, err:find("^Game Kit") and "kit" or "cart") end
  kos.view = "run"
  kos.player = nil
  local missing = cart.checklist(kos.cart)
  if #missing > 0 then status(i18n.t("os.checklist", { list = table.concat(missing, ", ") }), ACCENT)
  else status(i18n.t("os.ready"), GOOD) end
end

function kos.save()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  if cart.save_code(kos.cart, kos.editor and kos.editor:text() or kos.cart.code) then
    kos.editor.dirty = false
    status(i18n.t("os.saved"), GOOD)
  else
    status(i18n.t("os.save_failed"), BAD)
  end
end

function kos.show_asm()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  local ok, err, line = cart.boot(kos.machine, kos.cart, kos.editor:text())
  if not ok then return show_error(err, line, "cart") end
  kos.asm_text, kos.asm_top, kos.view = kos.machine:disasm(), 1, "asm"
end

local function back()
  kos.player = nil
  if kos.view == "run" or kos.view == "asm" then kos.view = "editor"
  elseif kos.view == "desktop" then kos.quit = true
  else kos.view = "desktop" end
end

-- Buttons of the current view: {label key, action, x, y, w, h}.
local function buttons()
  local b = {}
  local function add(key, fn, x, y, w, h) b[#b + 1] = { key = key, fn = fn, x = x, y = y, w = w, h = h } end
  if kos.view == "desktop" then
    local function app(name) return function() kos.open_app(name) end end
    local icons = { { "os.carts", function() kos.view = "carts"; kos.carts = cart.list() end },
                    { "os.code", function() if kos.cart then kos.view = "editor" else status(i18n.t("os.no_cart"), BAD) end end },
                    { "os.art", app("art") }, { "os.anim", app("anim") }, { "os.level", app("level") },
                    { "os.sound", app("sound") }, { "os.music", app("music") }, { "os.library", app("library") },
                    { "os.net", app("net") }, { "os.run", kos.run }, { "os.off", function() kos.quit = true end } }
    for i, ic in ipairs(icons) do add(ic[1], ic[2], 14 + ((i - 1) % 6) * 76, 80 + ((i - 1) // 6) * 64, 70, 50) end
  else
    local x = kos.W
    local function right(key, fn) x = x - 66; add(key, fn, x, 2, 62, 14) end
    right("os.back", back)
    if kos.view == "editor" then
      right("os.asm", kos.show_asm)
      right("os.save", kos.save)
      right("os.run", kos.run)
    elseif kos.view == "app" then
      right("os.save", kos.save)
      right("os.run", kos.run)
    elseif kos.view == "run" then
      right("os.stop", back)
      if require("story").can_enter() then
        x = x - 66
        add("enter.button", function() kos.enter_requested = true end, x, 2, 62, 14)
      end
    end
  end
  return b
end

local function inside(b, x, y) return x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h end

-- A click or tap at (x, y) in canvas pixels.
function kos.click(x, y)
  for _, b in ipairs(buttons()) do
    if inside(b, x, y) then b.fn(); return true end
  end
  if kos.view == "carts" then
    local i = math.floor((y - 30) / 14) + 1
    if kos.carts[i] then select_cart(kos.carts[i]); return true end
  elseif kos.view == "editor" then
    if kos.touch and y >= kos.H - keyboard.h then
      local k = keyboard.hit(keyboard.layout(0, kos.H - keyboard.h, kos.W), x, y)
      local action = k and keyboard.press(k.label)
      if action == "backspace" then kos.editor:backspace()
      elseif action == "newline" then kos.editor:newline()
      elseif action then kos.editor:insert(action) end
      return k ~= nil
    end
    kos.editor:click(x, y, 4, 20)
    return true
  end
  return false
end

local function ctrl() return bs.key_down("Left Ctrl") or bs.key_down("Right Ctrl") end

-- Mouse or first finger: position, held, just pressed.
function kos.pointer()
  local mx, my = bs.mouse()
  local p = { x = mx, y = my, down = bs.mouse_down(1), pressed = bs.mouse_pressed(1) }
  local t = bs.touches()[1]
  if t then p = { x = t.x, y = t.y, down = not t.ended, pressed = t.began } end
  return p
end

-- buttons: {left, right, up, down, a, b} for the running cart.
function kos.update(dt, pad, touch_active)
  kos.touch = touch_active
  if bs.key_pressed("Escape") then back() end
  local p = kos.pointer()
  local handled = p.pressed and kos.view ~= "run" and kos.view ~= "app" and kos.click(p.x, p.y)
  if kos.view == "app" then
    if p.pressed and kos.click(p.x, p.y) then p.pressed = false end
    if kos.view == "app" then kos.app.update(dt, p) end
    if kos.app.message then status(i18n.t("os.peek"), ACCENT); kos.app.message = nil end
  elseif kos.view == "desktop" then
    if bs.key_pressed("Return") then kos.view = "carts"; kos.carts = cart.list() end
  elseif kos.view == "carts" then
    if bs.key_pressed("Down") then kos.selected = math.min(#kos.carts, kos.selected + 1) end
    if bs.key_pressed("Up") then kos.selected = math.max(1, kos.selected - 1) end
    if bs.key_pressed("Return") and kos.carts[kos.selected] then select_cart(kos.carts[kos.selected]) end
  elseif kos.view == "editor" then
    if ctrl() and bs.key_pressed("R") then kos.run()
    elseif ctrl() and bs.key_pressed("S") then kos.save()
    elseif bs.key_pressed("F7") then kos.show_asm()
    elseif not ctrl() then kos.editor:update(dt) end
  elseif kos.view == "asm" then
    if bs.key_pressed("Down") or bs.key_pressed("PageDown") then kos.asm_top = kos.asm_top + 10 end
    if bs.key_pressed("Up") or bs.key_pressed("PageUp") then kos.asm_top = math.max(1, kos.asm_top - 10) end
  elseif kos.view == "run" then
    if p.pressed then kos.click(p.x, p.y) end
    kos.machine:frame(pad)
    local song = kos.machine:music()
    if song then
      local songs = kos.cart.info.songs or {}
      kos.player = songs[song] and seq.new(songs[song], kos.cart.info.instruments) or nil
    end
    if kos.player then seq.update(kos.player, dt) end
    local st, err, line, where = kos.machine:status()
    if st == "error" then show_error(err, line, where) end
  end
  return handled
end

local function draw_bar(title)
  local cv = kos.screen
  cv:fill(0, 0, kos.W, 18, BAR)
  cv:text(title, 6, 5, TEXT)
end

local function draw_buttons()
  for _, b in ipairs(buttons()) do
    kos.screen:fill(b.x, b.y, b.w, b.h, 0x2A3550FF)
    kos.screen:rect(b.x, b.y, b.w, b.h, ACCENT)
    local label = i18n.t(b.key)
    kos.screen:text(label, b.x + (b.w - #label * 8) // 2, b.y + (b.h - 8) // 2, TEXT)
  end
end

local function draw_status()
  kos.screen:fill(0, kos.H - 12, kos.W, 12, BAR)
  kos.screen:text(kos.message:sub(1, 59), 4, kos.H - 10, kos.message_color)
end

function kos.draw()
  local cv = kos.screen
  cv:clear(BG)
  if kos.view == "run" then
    cv:blit(kos.machine:screen(), 0, 0, 240, 135, 0, 0, false, 2)
    draw_buttons()
    return cv
  end
  if kos.view == "desktop" then
    draw_bar("KITE-16")
    cv:text(kos.cart and (kos.cart.info.title or kos.cart.id) or "", 30, 60, ACCENT)
  elseif kos.view == "carts" then
    draw_bar(i18n.t("os.carts"))
    for i, c in ipairs(kos.carts) do
      local y = 30 + (i - 1) * 14
      if i == kos.selected then cv:fill(0, y - 3, kos.W, 13, BAR) end
      cv:text(c.id .. "  (" .. i18n.t(c.source == "user" and "os.mine" or "os.sample") .. ")", 12, y, TEXT)
    end
  elseif kos.view == "editor" then
    draw_bar((kos.cart.info.title or kos.cart.id) .. (kos.editor.dirty and " *" or ""))
    local h = kos.H - 20 - 14 - (kos.touch and keyboard.h or 0)
    kos.editor:draw(cv, 4, 22, kos.W - 8, h)
    if kos.touch then keyboard.draw(cv, keyboard.layout(0, kos.H - keyboard.h, kos.W)) end
  elseif kos.view == "app" then
    local title = kos.cart and (kos.cart.info.title or kos.cart.id) .. " - " or ""
    draw_bar(title .. i18n.t("os." .. kos.app_name) .. (kos.cart and kos.cart.dirty and " *" or ""))
    kos.app.draw(cv)
  elseif kos.view == "asm" then
    draw_bar(i18n.t("os.asm_view"))
    local n = 0
    for line in kos.asm_text:gmatch("[^\n]*") do
      n = n + 1
      local row = n - kos.asm_top
      if row >= 0 and row < 23 then cv:text(line:sub(1, 59), 4, 22 + row * 10, line:find("^%s*;") and DIM or TEXT) end
    end
  end
  draw_buttons()
  if not (kos.view == "editor" and kos.touch) then draw_status() end
  return cv
end

return kos
