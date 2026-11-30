-- KITE-Net: publish the current cart, read what players say about your games, and shop.
local ui = require("kite.ui")
local i18n = require("i18n")
local progress = require("progress")
local night = require("net.night")
local shop = require("net.shop")
local share = require("kite.share")
local app = { tab = "publish" }

function app.open(c)
  app.cart = c
  app.selected = app.selected or 1
  app.message = nil
end

local function tabs()
  local b = {}
  for i, t in ipairs({ "publish", "games", "shop", "share" }) do
    b[#b + 1] = { x = 4 + (i - 1) * 100, y = 22, w = 96, h = 14, label = i18n.t("net." .. t), tab = t }
  end
  return b
end

local function publish_button() return { x = 4, y = 200, w = 120, h = 16, label = i18n.t("net.publish_now") } end
local function export_button() return { x = 4, y = 44, w = 160, h = 16, label = i18n.t("net.export") } end

-- The code to export: what is in the editor right now, if it belongs to this cart.
local function live_code(c)
  local kos = require("kite.os")
  return kos.cart == c and kos.editor and kos.editor:text() or c.code
end

function app.update(dt, p)
  if not p.pressed then return end
  local t = ui.hit(tabs(), p.x, p.y)
  if t then app.tab, app.selected = t.tab, 1; return end
  if app.tab == "publish" and app.cart and ui.inside(publish_button(), p.x, p.y) then
    app.notice = night.publish(app.cart) and i18n.t("net.published") or i18n.t("net.not_ready")
  elseif app.tab == "games" and p.y >= 44 then
    local i = math.floor((p.y - 44) / 11) + 1
    if progress.get().published[i] then app.selected = i end
  elseif app.tab == "shop" and p.y >= 44 then
    local item = shop.items[math.floor((p.y - 44) / 12) + 1]
    if item then app.notice = shop.buy(item) and i18n.t("net.bought") or i18n.t("net.cannot_buy") end
  elseif app.tab == "share" and app.cart and ui.inside(export_button(), p.x, p.y) then
    local path = share.export(app.cart, live_code(app.cart))
    app.notice = path and i18n.t("net.exported", { file = path }) or i18n.t("os.save_failed")
  elseif app.tab == "share" and p.y >= 120 then
    local file = share.imports()[math.floor((p.y - 120) / 11) + 1]
    if file then
      local id, err = share.import(file)
      app.notice = id and i18n.t("net.imported", { id = id }) or i18n.t("net.import_" .. err)
    end
  end
end

local function stars(n)
  local s = ""
  for i = 1, 5 do s = s .. (i <= math.floor(n + 0.5) and "*" or ".") end
  return s
end

function app.draw(cv)
  local d = progress.get()
  for _, b in ipairs(tabs()) do ui.button(cv, b, b.tab == app.tab) end
  cv:text(i18n.t("net.status", { day = d.day, coins = d.coins, followers = d.followers }), 4, 230, ui.ACCENT)
  if app.tab == "publish" and not app.cart then
    cv:text(i18n.t("os.no_cart"), 4, 44, ui.TEXT)
  elseif app.tab == "publish" then
    local missing = require("kite.cart").checklist(app.cart)
    cv:text(app.cart.info.title or app.cart.id, 4, 44, ui.TEXT)
    for i, item in ipairs({ "level", "enemy", "boss", "loot" }) do
      local ok = true
      for _, m in ipairs(missing) do if m == item then ok = false end end
      cv:text((ok and "[x] " or "[ ] ") .. i18n.t("net.need_" .. item), 12, 60 + i * 12, ok and 0x00E436FF or 0xFF004DFF)
    end
    ui.button(cv, publish_button(), #missing == 0)
  elseif app.tab == "games" then
    local names = {}
    for _, g in ipairs(d.published) do names[#names + 1] = string.format("%-18s %s %3d", g.title:sub(1, 18), stars(night.stars(g)), g.plays) end
    ui.list(cv, 4, 44, 300, names, app.selected)
    local g = d.published[app.selected]
    if g then
      local y = 44 + (#names + 1) * 11
      for i = #g.reviews, math.max(1, #g.reviews - 7), -1 do
        local r = g.reviews[i]
        local text = r.name .. " " .. stars(r.stars) .. ": " .. i18n.t(r.key, r.params)
        cv:text(text:sub(1, 58), 4, y, r.bug and 0xFF77A8FF or ui.TEXT)
        y = y + 11
      end
    end
  elseif app.tab == "share" then
    if app.cart then ui.button(cv, export_button(), false) else cv:text(i18n.t("os.no_cart"), 4, 48, ui.TEXT) end
    cv:text(i18n.t("net.import_help"), 4, 72, ui.TEXT)
    cv:text((bs.user_root() .. "/imports"):sub(-58), 4, 84, ui.DIM)
    cv:text(i18n.t("net.import_web"), 4, 94, ui.DIM)
    cv:text(i18n.t("net.import_list"), 4, 106, ui.SEL)
    local files = share.imports()
    if #files == 0 then cv:text(i18n.t("net.import_none"), 12, 120, ui.DIM) end
    for i, f in ipairs(files) do cv:text("> " .. f, 12, 120 + (i - 1) * 11, ui.TEXT) end
  else
    for i, item in ipairs(shop.items) do
      local owned = progress.owns(item.id)
      local y = 44 + (i - 1) * 12
      cv:text(string.format("%-28s %s", i18n.t("shop." .. item.id), owned and i18n.t("net.owned") or (item.price .. " c")), 8, y,
              owned and ui.DIM or ui.TEXT)
    end
  end
  if app.notice then cv:text(app.notice:sub(1, 42), 140, 204, ui.ACCENT) end
end

return app
