-- Settings: one row per option; clicking the value steps to the next choice.
local ui = require("kite.ui")
local i18n = require("i18n")
local settings = require("settings")
local app = {}

function app.open() end

local function value_text(o)
  local v = settings.get(o.id)
  if type(v) == "boolean" then return i18n.t(v and "set.on" or "set.off") end
  if type(v) == "number" then return string.format("%g x", v) end
  return i18n.t("set." .. o.id .. "." .. v)
end

function app.rows()
  local rows = {}
  for i, o in ipairs(settings.OPTIONS) do
    rows[i] = { option = o, x = 300, y = 26 + (i - 1) * 22, w = 160, h = 16 }
  end
  return rows
end

function app.update(dt, p)
  if not p.pressed then return end
  local r = ui.hit(app.rows(), p.x, p.y)
  if not r then return end
  settings.cycle(r.option.id)
  if r.option.id == "language" then
    local lang = settings.get("language")
    i18n.set(lang == "auto" and i18n.detect(bs.locale()) or lang)
  end
end

function app.draw(cv)
  for _, r in ipairs(app.rows()) do
    cv:text(i18n.t("set." .. r.option.id), 4, r.y + 4, ui.TEXT)
    r.label = value_text(r.option)
    ui.button(cv, r, false)
  end
  cv:text(i18n.t("set.vr_note"), 4, 26 + #settings.OPTIONS * 22 + 6, ui.DIM)
end

return app
