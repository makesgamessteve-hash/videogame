-- A bot for Hollow Lantern: it walks the whole solution with the mouse, like a person would. It picks
-- a verb (or an item) in the panel below, clicks the hotspot, clicks through what is said and picks
-- the questions it wants in conversations.
local bot = {}

-- { "go", exit } { "look", spot } { "use", spot } { "talk", person, questions }
-- { "item", item, spot, questions } { "combine", item, item }
bot.SOLUTION = {
  { "talk", "odran", { "q_key", "q_how", "q_bye" } },
  { "use", "shelf" }, { "use", "drawer" }, { "item", "matches_wet", "stove" },
  { "go", "door0" }, { "use", "shed" }, { "item", "trowel", "garden" },
  { "go", "to_village" }, { "talk", "fen", { "q_fsaw", "q_bye" } }, { "go", "to_jetty" },
  { "talk", "maud", { "q_oil", "q_saw", "q_bye" } }, { "item", "worms", "maud" },
  { "talk", "maud", { "q_knife", "q_bye" } },
  { "combine", "oil", "lamp" }, { "combine", "matches", "lamp_oil" },
  { "item", "knife", "rope" }, { "item", "knife", "sail" }, { "use", "net" }, { "combine", "sailcloth", "twine" },
  { "go", "to_village2" }, { "go", "to_yard" }, { "go", "to_light" },
  { "item", "oil", "valve" }, { "item", "key", "tower_door" }, { "use", "tower_door" },
  { "look", "window7" }, { "go", "up" }, { "look", "lantern" }, { "use", "nail" }, { "item", "wick", "lantern" },
  { "go", "down8" }, { "go", "down" }, { "go", "to_yard2" }, { "go", "to_village" },
  { "item", "nail", "ivo", { "q_smug", "q_bye" } },
  { "go", "to_cliff" }, { "item", "rope", "ring" }, { "use", "edge" },
  { "item", "crowbar", "crate" }, { "look", "sack" }, { "go", "climb_up" },
  { "go", "to_village3" }, { "go", "to_yard" }, { "go", "to_light" }, { "use", "tower_door" }, { "go", "up" },
  { "item", "lens", "lantern" }, { "item", "lamp_lit", "lantern" },
}

function bot.new(steps) return { t = 0, i = 1, steps = steps or bot.SOLUTION, wait = false, clicks = 0 } end
function bot.done(st, m) return m:global("state") == "end" or st.i > #st.steps + 1 end

local function find_spot(m, id)
  for _, s in ipairs(m:global("spots")) do if s[1] == id then return s[2] + s[4] // 2, s[3] + s[5] // 2 end end
end
local function slot(m, item)
  for i, it in ipairs(m:global("inv")) do
    if it == item then return 74 + (i - 1) % 8 * 19 + 9, 143 + (i - 1) // 8 * 19 + 9 end
  end
  error("Hollow Lantern bot: no " .. item .. " in the inventory at step " .. tostring(item))
end
local VERB = { look = 0, use = 1, talk = 2, item = 1, combine = 1 }

-- where to click this frame (or nil)
local function decide(st, m)
  local state = m:global("state")
  if not state then return nil end
  if state == "title" then return 160, m:global("has_save") and 135 or 121 end
  local queue = m:global("queue")
  if queue and #queue > 0 then return 160, 80 end
  local step = st.steps[st.i]
  if state == "talk" then
    local opts, want = m:global("opts") or {}, step and step[4] or step and step[3] or {}
    if type(want) ~= "table" then want = {} end
    st.asked = st.asked or 1
    local q = want[st.asked] or "q_bye"
    for k, o in ipairs(opts) do
      if o[1] == q then st.asked = st.asked + 1; return 160, 144 + (k - 1) * 8 end
    end
    for k, o in ipairs(opts) do if o[1] == "q_bye" then return 160, 144 + (k - 1) * 8 end end
    return nil
  end
  if m:global("walking") then return nil end
  if st.wait then
    if m:global("acts") > st.acts then st.wait = false; st.i = st.i + 1; st.asked = nil end
    return nil
  end
  if not step then st.i = st.i + 1; return nil end
  local kind = step[1]
  if kind ~= "go" and m:global("verb") ~= VERB[kind] and m:global("held") == "" then
    return 30, 147 + VERB[kind] * 12
  end
  if kind == "combine" then
    if m:global("held") ~= step[2] then return slot(m, step[2]) end
    st.i = st.i + 1
    return slot(m, step[3])
  end
  if kind == "item" and m:global("held") ~= step[2] then return slot(m, step[2]) end
  local x, y = find_spot(m, step[2 + (kind == "item" and 1 or 0)])
  if not x then error("Hollow Lantern bot: no hotspot for step " .. st.i .. " in scene " .. m:global("scene")) end
  st.wait, st.acts = true, m:global("acts")
  return x, y
end

function bot.buttons(st, m)
  st.t = st.t + 1
  if st.t % 2 == 0 then
    m:mouse(st.x or 0, st.y or 0, false)
    return {}
  end
  local x, y = decide(st, m)
  if x then
    st.x, st.y = x, y
    st.clicks = st.clicks + 1
    m:mouse(x, y, true)
  end
  return {}
end

return bot
