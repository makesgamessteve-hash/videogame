-- KITE OS: what you see when you sit at the KITE-16. A desktop, the cartridge list, the code
-- editor (with an assembly view) and the game screen. Everything is drawn into one 480x270 canvas
-- that the bedroom shows full-screen or on the monitor.
local i18n = require("i18n")
local cart = require("kite.cart")
local editor = require("kite.editor")
local blocks_editor = require("kite.blocks.editor")
local keyboard = require("kite.keyboard")
local seq = require("audio.sequencer")

local APPS = { art = "kite.apps.sprites", anim = "kite.apps.anim", level = "kite.apps.level",
               sound = "kite.apps.sound", music = "kite.apps.music", library = "kite.apps.library",
               net = "kite.apps.net", voxel = "kite.apps.voxel", messages = "kite.apps.messages",
               settings = "kite.apps.settings" }
local NO_CART = { net = true, messages = true, settings = true }

local kos = { W = 480, H = 270 }

local CART_ROWS = 15 -- carts per page in the cartridge list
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

function kos.notify(text) status(text, GOOD) end

function kos.open_app(name)
  if not kos.cart and not NO_CART[name] then return status(i18n.t("os.no_cart"), BAD) end
  if not NO_CART[name] then require("story").event("edited:" .. name) end
  kos.app_name, kos.app = name, require(APPS[name])
  kos.app.open(kos.cart)
  kos.view = "app"
end

-- A scratch cart for code from the books ("Try it"); it is not saved unless the player saves it.
function kos.load_playground(code, lang)
  lang = cart.FILES[lang] and lang ~= "blocks" and lang or "python"
  kos.cart = { id = "playground", source = "playground", lang = lang,
               info = { title = "Playground", language = lang }, levels = {}, code = code }
  kos.cart.code_file = cart.FILES[lang]
  kos.editor = editor.new(code, kos.cart.lang)
  kos.view = "editor"
  status(i18n.t("os.welcome"))
end

-- What to boot: the live blocks program, or the editor's text.
function kos.source() return kos.cart.lang == "blocks" and kos.editor.program or kos.editor:text() end

-- Blocks carts edit in the blocks view, everything else in the text editor.
function kos.code_view() return kos.cart and kos.cart.lang == "blocks" and "blocks" or "editor" end

local function open_editor(c)
  kos.cart = c
  kos.editor = c.lang == "blocks" and blocks_editor.new(c.code, c.info) or editor.new(c.code, c.lang)
  kos.view = kos.code_view()
end

local function select_cart(entry)
  local c, err = cart.read(entry.id, entry.source)
  if not c then return status(err, BAD) end
  open_editor(c)
  status(c.info.title or c.id)
  require("story").event("opened:" .. c.id)
end

local function show_error(err, line, where, block)
  kos.view = kos.code_view()
  err = i18n.error(err)
  if kos.view == "blocks" then
    kos.editor:mark_error(block or (line and kos.cart.compiled and kos.cart.compiled.map[line]))
    status(err, BAD)
  elseif where == "kit" then
    status(i18n.t("os.kit_error", { line = line, msg = err }), BAD)
  else
    kos.editor.error_line = line
    kos.editor:goto_line(line or 1)
    status(i18n.t("os.error", { line = line, msg = err }), BAD)
  end
end

function kos.run()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  kos.editor.error_line, kos.editor.error_block = nil, nil
  local ok, err, line, block = cart.boot(kos.machine, kos.cart, kos.source())
  if not ok then return show_error(err, line, err:find("^Game Kit") and "kit" or "cart", block) end
  kos.view = "run"
  kos.player, kos.run_frames = nil, 0
  local story = require("story")
  story.event("ran")
  story.event("ran:" .. kos.cart.id)
  story.event("ran_lang:" .. kos.cart.lang)
  local missing = cart.checklist(kos.cart)
  if #missing > 0 then status(i18n.t("os.checklist", { list = table.concat(missing, ", ") }), ACCENT)
  else status(i18n.t("os.ready"), GOOD) end
end

function kos.save()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  if cart.save_code(kos.cart, kos.editor and kos.editor:text() or kos.cart.code) then
    kos.editor.dirty = false
    status(i18n.t("os.saved"), GOOD)
    require("story").event("saved")
  else
    status(i18n.t("os.save_failed"), BAD)
  end
end

function kos.show_asm()
  if not kos.cart then return status(i18n.t("os.no_cart"), BAD) end
  local ok, err, line, block = cart.boot(kos.machine, kos.cart, kos.source())
  if not ok then return show_error(err, line, "cart", block) end
  kos.asm_text, kos.asm_top, kos.view = kos.machine:disasm(), 1, "asm"
end

-- Blocks → Python, one way: the first press asks, the second converts.
function kos.convert()
  if not kos.convert_armed then
    kos.convert_armed = true
    return status(i18n.t("blk.convert_ask"), ACCENT)
  end
  kos.convert_armed = false
  local result = kos.editor:python()
  if not result then return status(kos.editor.compile_error, BAD) end
  local c = kos.cart
  c.lang, c.info.language, c.code_file, c.info.code = "python", "python", "main.py", "main.py"
  kos.editor = editor.new(result.code, "python")
  kos.editor.dirty = true
  kos.view = "editor"
  status(i18n.t("blk.converted"), GOOD)
end

local function back()
  kos.player = nil
  if kos.view == "run" or kos.view == "asm" then kos.view = kos.code_view()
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
                    { "os.code", function() if kos.cart then kos.view = kos.code_view() else status(i18n.t("os.no_cart"), BAD) end end },
                    { "os.art", app("art") }, { "os.anim", app("anim") }, { "os.level", app("level") },
                    { "os.sound", app("sound") }, { "os.music", app("music") }, { "os.library", app("library") },
                    { "os.net", app("net") }, { "os.run", kos.run }, { "os.off", function() kos.quit = true end },
                    { "os.voxel", app("voxel") }, { "os.messages", app("messages") },
                    { "os.settings", app("settings") } }
    for i, ic in ipairs(icons) do add(ic[1], ic[2], 14 + ((i - 1) % 6) * 76, 80 + ((i - 1) // 6) * 64, 70, 50) end
  else
    local x = kos.W
    local function right(key, fn) x = x - 66; add(key, fn, x, 2, 62, 14) end
    right("os.back", back)
    if kos.view == "editor" then
      right("os.asm", kos.show_asm)
      right("os.save", kos.save)
      right("os.run", kos.run)
    elseif kos.view == "blocks" then
      right("blk.convert", kos.convert)
      right(kos.editor.show_python and "blk.blocks" or "blk.python", function()
        kos.editor:toggle_python()
        if kos.editor.show_python then require("story").event("python_view") end
      end)
      right("os.save", kos.save)
      right("os.run", kos.run)
    elseif kos.view == "carts" and #kos.carts > CART_ROWS then
      local pages = math.ceil(#kos.carts / CART_ROWS)
      local function page(d) return function() kos.selected = ((kos.selected - 1) // CART_ROWS + d) % pages * CART_ROWS + 1 end end
      right("os.page_next", page(1))
      right("os.page_prev", page(-1))
    elseif kos.view == "app" and not NO_CART[kos.app_name] then
      right("os.save", kos.save)
      right("os.run", kos.run)
    elseif kos.view == "run" then
      right("os.stop", back)
      if require("story").can_enter() and #(kos.cart.info.levels or {}) > 0 then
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
    local row = math.floor((y - 30) / 14) -- only the rows shown on this page
    local i = row + 1 + (kos.selected - 1) // CART_ROWS * CART_ROWS
    if y >= 27 and row < CART_ROWS and kos.carts[i] then select_cart(kos.carts[i]); return true end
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

-- Gamepad (and VR controller) players steer a cursor; A clicks, B goes back. In the code editor the
-- on-screen keyboard appears, so the KITE works without a real keyboard.
function kos.pad_pointer(p, pad)
  if bs.last_device() ~= "gamepad" or kos.view == "run" or kos.view == "blocks" then kos.pad_cursor = nil; return p end
  local c = kos.pad_cursor or { x = kos.W // 2, y = kos.H // 2 }
  kos.pad_cursor = c
  c.x = math.max(0, math.min(kos.W - 1, c.x + ((pad[2] and 3 or 0) - (pad[1] and 3 or 0))))
  c.y = math.max(0, math.min(kos.H - 1, c.y + ((pad[4] and 3 or 0) - (pad[3] and 3 or 0))))
  p = { x = c.x, y = c.y, down = pad[5], pressed = pad[5] and not kos.pad_a }
  if pad[6] and not kos.pad_b then back() end
  kos.pad_a, kos.pad_b = pad[5], pad[6]
  return p
end

-- buttons: {left, right, up, down, a, b} for the running cart.
function kos.update(dt, pad, touch_active)
  local p = kos.pad_pointer(kos.pointer(), pad)
  kos.touch = touch_active or kos.pad_cursor ~= nil
  local editing = kos.view == "blocks" and kos.editor.edit
  if bs.key_pressed("Escape") and not editing then back() end
  if kos.view == "blocks" then
    p = kos.editor:pointer(p, pad)
    if not (p.pressed and not kos.editor.edit and kos.click(p.x, p.y)) then kos.editor:update(dt, p) end
    if ctrl() and bs.key_pressed("R") then kos.run() elseif ctrl() and bs.key_pressed("S") then kos.save() end
    return true
  end
  local handled = p.pressed and kos.view ~= "run" and kos.view ~= "app" and kos.click(p.x, p.y)
  if kos.view == "app" then
    if p.pressed and kos.click(p.x, p.y) then p.pressed = false end
    if kos.view == "app" then kos.app.update(dt, p) end
    if kos.app.message == "peek" then kos.peek_level = (kos.app.level or 1) - 1 end
    if kos.app.storm then kos.storm_request, kos.app.storm = kos.app.storm, nil end
    kos.app.message = nil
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
    local sx = cart.model(kos.cart) == 32 and 1.5 or 2 -- KITE screen pixels per canvas pixel
    kos.machine:mouse(p.x / sx, p.y / sx, p.down, bs.mouse_down(3))
    kos.machine:frame(pad)
    cart.persist(kos.machine, kos.cart)
    local song = kos.machine:music()
    if song then
      local songs = kos.cart.info.songs or {}
      kos.player = songs[song] and seq.new(songs[song], kos.cart.info.instruments) or nil
    end
    if kos.player then seq.update(kos.player, dt) end
    local st, err, line, where = kos.machine:status()
    if st == "error" then show_error(err, line, where) end
    kos.run_frames = (kos.run_frames or 0) + 1
    -- the KITE's own boot screen runs on without hanging: Grandma's bug is fixed
    if kos.run_frames == 240 and kos.cart.id == "kite_boot" and st ~= "error" then require("story").event("boot_fixed") end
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
    local scr = kos.machine:screen()
    local w, h = bs.texture_size(scr)
    cv:stretch(scr, 0, 0, w, h, 0, 0, kos.W, kos.H, false)
    draw_buttons()
    return cv
  end
  if kos.view == "desktop" then
    draw_bar("KITE-16")
    cv:text(kos.cart and (kos.cart.info.title or kos.cart.id) or "", 30, 60, ACCENT)
  elseif kos.view == "carts" then
    draw_bar(i18n.t("os.carts"))
    local first = (kos.selected - 1) // CART_ROWS * CART_ROWS
    for i = first + 1, math.min(#kos.carts, first + CART_ROWS) do
      local c, y = kos.carts[i], 30 + (i - first - 1) * 14
      if i == kos.selected then cv:fill(0, y - 3, kos.W, 13, BAR) end
      cv:text(c.id .. "  (" .. i18n.t(c.source == "user" and "os.mine" or "os.sample") .. ")", 12, y, TEXT)
    end
  elseif kos.view == "editor" then
    draw_bar((kos.cart.info.title or kos.cart.id) .. (kos.editor.dirty and " *" or ""))
    local h = kos.H - 20 - 14 - (kos.touch and keyboard.h or 0)
    kos.editor:draw(cv, 4, 22, kos.W - 8, h)
    if kos.touch then keyboard.draw(cv, keyboard.layout(0, kos.H - keyboard.h, kos.W)) end
  elseif kos.view == "blocks" then
    draw_bar((kos.cart.info.title or kos.cart.id) .. (kos.editor.dirty and " *" or ""))
    kos.editor:draw(cv)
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
  if not ((kos.view == "editor" and kos.touch) or (kos.view == "blocks" and kos.editor.edit)) then draw_status() end
  local c = kos.pad_cursor
  if c then -- the pad cursor: a small arrow
    for i = 0, 6 do cv:fill(c.x, c.y + i, 7 - i, 1, i % 6 == 0 and 0x000000FF or 0xFFFFFFFF) end
  end
  return cv
end

return kos
