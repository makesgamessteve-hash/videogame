-- Player-facing text in English and German. Strings live in data/core/i18n/<lang>.lua
-- (mods can override them). Placeholders look like {name}.
local i18n = { languages = { "en", "de" } }

local tables = {}
local current = "en"

local function load_lang(lang)
  if tables[lang] then return tables[lang] end
  local src = bs.read("i18n/" .. lang .. ".lua")
  if not src then return nil end
  local chunk = assert(load(src, "@i18n/" .. lang .. ".lua", "t", {}))
  tables[lang] = chunk()
  -- mods add or change strings with i18n/<lang>-<mod>.lua (only strings, no code runs)
  for _, name in ipairs(bs.list_dir("i18n")) do
    if name:match("^" .. lang .. "%-[%w_]+%.lua$") then
      local ok, t = pcall(load(bs.read("i18n/" .. name), "@i18n/" .. name, "t", {}) or error) -- a broken file is skipped
      for k, v in pairs(ok and type(t) == "table" and t or {}) do
        if type(k) == "string" and type(v) == "string" then tables[lang][k] = v end
      end
    end
  end
  return tables[lang]
end

-- Pick the starting language from a system locale such as "de" or "en".
function i18n.detect(locale)
  for _, l in ipairs(i18n.languages) do
    if locale == l then return l end
  end
  return "en"
end

function i18n.set(lang)
  if not load_lang(lang) then return false end
  current = lang
  return true
end

function i18n.lang()
  return current
end

function i18n.next_language()
  for i, l in ipairs(i18n.languages) do
    if l == current then return i18n.languages[i % #i18n.languages + 1] end
  end
end

-- Translate key; missing keys show up as "[key]" so they are easy to spot.
function i18n.t(key, params)
  local s = (load_lang(current) or {})[key] or (load_lang("en") or {})[key]
  if not s then return "[" .. key .. "]" end
  if params then
    s = s:gsub("{(%w+)}", function(k) return params[k] ~= nil and tostring(params[k]) or "{" .. k .. "}" end)
  end
  return s
end

-- Error messages from the KITE-16 come in English; show them in the player's language when we can.
local error_tables = {}
function i18n.error(msg)
  msg = tostring(msg)
  if current == "en" then return msg end
  if error_tables[current] == nil then
    local src = bs.read("i18n/errors_" .. current .. ".lua")
    error_tables[current] = src and assert(load(src, "@i18n/errors_" .. current .. ".lua", "t", {}))() or false
  end
  for _, e in ipairs(error_tables[current] or {}) do
    if msg:find(e[1]) then return (msg:gsub(e[1], e[2], 1)) end
  end
  return msg
end

-- All keys of a language (for completeness tests).
function i18n.keys(lang)
  local keys = {}
  for k in pairs(load_lang(lang) or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

return i18n
