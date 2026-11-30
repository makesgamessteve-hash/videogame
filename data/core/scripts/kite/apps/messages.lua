-- KITE Messages: today's call from Grandma Ada or Mo, the day's tasks, Mo's challenges and the
-- trophy shelf. After the festival: New Game+ and the Storm Machine. "Grown-ups" (behind a small
-- maths question) turns on teacher mode, where any day and any night can be chosen.
local ui = require("kite.ui")
local i18n = require("i18n")
local story = require("story")
local app = { tab = "today" }

local TABS = { "today", "challenges", "trophies", "grownups" }
local DISTRICTS = { "street", "park", "river", "tower", "square" }

function app.open()
  app.notice, app.storm = nil, nil
end

-- Split text into lines of at most `width` characters.
function app.wrap(text, width)
  local lines, line = {}, ""
  for word in text:gmatch("%S+") do
    if #line > 0 and #line + 1 + #word > width then lines[#lines + 1], line = line, word
    else line = #line > 0 and line .. " " .. word or word end
  end
  if #line > 0 then lines[#lines + 1] = line end
  return lines
end

-- A new maths question for the grown-ups gate (deterministic from the frame counter).
function app.new_question()
  local n = bs.frames()
  local a, b = 6 + n % 4, 7 + (n // 4) % 3
  local answers = { a * b, a * b + 1, a * b - a, a * b + b }
  local shift = n % 4 -- the right answer is not always first
  local q = { a = a, b = b, answers = {} }
  for i = 1, 4 do q.answers[i] = answers[(i + shift - 1) % 4 + 1] end
  app.question = q
end

local function tabs()
  local b = {}
  for i, t in ipairs(TABS) do b[#b + 1] = { x = 4 + (i - 1) * 96, y = 22, w = 92, h = 14, label = i18n.t(t == "trophies" and "msg.trophies_tab" or "msg." .. t), tab = t } end
  return b
end

-- Buttons of the current tab: {x, y, w, h, label, fn}.
function app.buttons()
  local b = {}
  local function add(x, y, w, label, fn) b[#b + 1] = { x = x, y = y, w = w, h = 14, label = label, fn = fn } end
  if app.tab == "today" and story.finished() then
    add(4, 200, 110, i18n.t("msg.new_game_plus"), function() story.new_game_plus(); app.notice = i18n.t("msg.new_game_plus_done") end)
    for i, d in ipairs(DISTRICTS) do add(4 + (i - 1) * 94, 220, 90, i18n.t("district." .. d), function() app.storm = d end) end
  elseif app.tab == "grownups" and not app.unlocked then
    if not app.question then app.new_question() end
    for i, v in ipairs(app.question.answers) do
      add(4 + (i - 1) * 60, 80, 56, tostring(v), function()
        if v == app.question.a * app.question.b then app.unlocked = true else app.new_question() end
      end)
    end
  elseif app.tab == "grownups" then
    add(4, 80, 150, i18n.t(story.teacher() and "msg.teacher_off" or "msg.teacher_on"), function() story.set_teacher(not story.teacher()) end)
    if story.teacher() then
      add(4, 100, 70, i18n.t("msg.day_back"), function() story.go_to_day(story.day() - 1) end)
      add(80, 100, 70, i18n.t("msg.day_next"), function() story.go_to_day(story.day() + 1) end)
    end
  end
  return b
end

function app.update(dt, p)
  if not p.pressed then return end
  local t = ui.hit(tabs(), p.x, p.y)
  if t then app.tab, app.notice = t.tab, nil; return end
  local b = ui.hit(app.buttons(), p.x, p.y)
  if b then b.fn() end
end

local function check(cv, done, text, x, y)
  cv:text((done and "[x] " or "[ ] ") .. text, x, y, done and 0x00E436FF or ui.TEXT)
end

function app.draw(cv)
  for _, b in ipairs(tabs()) do ui.button(cv, b, b.tab == app.tab) end
  local s = story.state()
  if app.tab == "today" then
    local day = story.day()
    cv:text(i18n.t("msg.day", { day = math.min(day, story.DAYS), days = story.DAYS }), 4, 44, ui.ACCENT)
    local who = story.call()
    if story.finished() then
      for i, line in ipairs(app.wrap(i18n.t("msg.sandbox"), 58)) do cv:text(line, 4, 58 + (i - 1) * 10, ui.TEXT) end
    elseif who then
      cv:text(i18n.t("msg.from_" .. who), 4, 58, ui.SEL)
      for i, line in ipairs(app.wrap(i18n.t("call." .. day), 58)) do cv:text(line, 4, 70 + (i - 1) * 10, ui.TEXT) end
      for i, t in ipairs(story.tasks()) do check(cv, t.done, i18n.t("task." .. t.id), 4, 130 + (i - 1) * 12) end
    end
  elseif app.tab == "challenges" then
    cv:text(i18n.t("msg.challenges_from_mo"), 4, 44, ui.SEL)
    for i, c in ipairs(story.campaign.challenges) do
      check(cv, s.challenges[c.id], i18n.t("challenge." .. c.id) .. "  +" .. c.coins .. " c", 4, 58 + (i - 1) * 12)
    end
  elseif app.tab == "trophies" then
    local got = 0
    for i, a in ipairs(story.campaign.achievements) do
      local has = s.achievements[a.id] == true
      if has then got = got + 1 end
      local x, y = 4 + ((i - 1) % 2) * 236, 58 + ((i - 1) // 2) * 12
      cv:text((has and "* " or "  ") .. (has and i18n.t("achievement." .. a.id) or "???"), x, y, has and 0xFFEC27FF or ui.DIM)
    end
    cv:text(i18n.t("msg.trophies", { n = got, total = #story.campaign.achievements }), 4, 44, ui.ACCENT)
  elseif not app.unlocked then
    if not app.question then app.new_question() end
    cv:text(i18n.t("msg.gate"), 4, 44, ui.TEXT)
    cv:text(app.question.a .. " x " .. app.question.b .. " = ?", 4, 62, ui.ACCENT)
  else
    for i, line in ipairs(app.wrap(i18n.t("msg.teacher_info"), 58)) do cv:text(line, 4, 44 + (i - 1) * 10, ui.TEXT) end
    if story.teacher() then cv:text(i18n.t("msg.day", { day = story.day(), days = story.DAYS }), 160, 103, ui.ACCENT) end
  end
  for _, b in ipairs(app.buttons()) do ui.button(cv, b, false) end
  if app.notice then cv:text(app.notice, 4, 186, ui.ACCENT) end
end

return app
