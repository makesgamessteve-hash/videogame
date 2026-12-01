-- Cartridges: folders with cart.json, code, levels and sprites. Built-in samples live in
-- data/core/carts (read-only); the player's own carts live in their user folder.
local json = require("lib.json")
local compile = require("kite.blocks.compile")
local i18n = require("i18n")

local cart = {}

-- Languages and their default code file.
cart.FILES = { python = "main.py", asm = "main.asm", blocks = "main.blocks", c = "main.c", scheme = "main.scm",
               haskell = "main.hs" }

local function reader(source)
  if source == "user" then return bs.user_read end
  return bs.read
end

-- Only folders that contain a cart.json count as carts.
function cart.list()
  local out = {}
  for _, src in ipairs({ { "sample", bs.list_dir("carts") }, { "user", bs.user_list("carts") } }) do
    for _, name in ipairs(src[2]) do
      if reader(src[1])("carts/" .. name .. "/cart.json") then out[#out + 1] = { id = name, source = src[1] } end
    end
  end
  return out
end

-- Load every file of a cart. Returns the cart table or nil, error.
function cart.read(id, source)
  local read = reader(source)
  local base = "carts/" .. id .. "/"
  local text = read(base .. "cart.json")
  if not text then return nil, "cart.json is missing" end
  local info, err = json.decode(text)
  if type(info) ~= "table" then return nil, "cart.json: " .. tostring(err) end
  local c = { id = id, source = source, info = info, info_text = text, levels = {} }
  c.lang = cart.FILES[info.language] and info.language or "python"
  c.code_file = info.code or cart.FILES[c.lang]
  c.code = read(base .. c.code_file) or ""
  c.sprites = info.sprites and read(base .. info.sprites)
  -- voxel models: the cart's own (voxels/<name>.vox) or, for library picks, the library's
  c.voxel_files = {}
  for _, name in ipairs(info.voxels or {}) do
    c.voxel_files[name] = read(base .. "voxels/" .. name .. ".vox") or bs.read("library/voxels/" .. name .. ".vox")
  end
  for _, name in ipairs(info.levels or {}) do
    local lt = read(base .. "levels/" .. name .. ".json")
    local level = lt and json.decode(lt)
    if type(level) ~= "table" then return nil, "level " .. name .. " is missing or broken" end
    c.levels[name] = level
  end
  return c
end

-- The publishing checklist: what a cart still needs before the lightning can pull you in.
function cart.checklist(c)
  local missing, kinds = {}, {}
  for _, t in pairs(c.info.things or {}) do kinds[t.type or "?"] = true end
  if #(c.info.levels or {}) == 0 then missing[#missing + 1] = "level" end
  if not kinds.enemy then missing[#missing + 1] = "enemy" end
  if not kinds.boss then missing[#missing + 1] = "boss" end
  if not (kinds.loot or kinds.upgrade) then missing[#missing + 1] = "loot" end
  return missing
end

-- Put a cart into a KITE machine and start it. Returns true or false, error, line (, block).
-- code: source text, or for Blocks carts also the program table itself (so errors point at its blocks).
function cart.boot(m, c, code)
  m:reset()
  m:model(cart.model(c))
  if c.sheet then c.sprites = bs.png_encode(c.sheet) end -- edits from the sprite editor
  if c.sprites then m:sprites(c.sprites) end
  m:json("_cart", json.encode(c.info))
  m:json("LANG", json.encode(i18n.lang()))
  m:json("GORE", require("settings").get("gore") and "true" or "false")
  local saved = c.id and bs.user_read(cart.save_path(c))
  if saved and pcall(json.decode, saved) then m:json("_save", saved) end
  m:json("_levels", next(c.levels) and json.encode(c.levels) or "{}")
  local kit = bs.read("kite/kit.py")
  if kit and not m:load("python", kit, true) then
    local _, err, line = m:status()
    return false, "Game Kit: " .. err, line
  end
  local glue = c.lang == "haskell" and bs.read("kite/haskell_glue.py")
  if glue and not m:load("python", glue, true) then
    local _, err, line = m:status()
    return false, "Game Kit: " .. err, line
  end
  local prelude = c.lang == "scheme" and bs.read("kite/prelude.scm")
  if prelude and not m:load("scheme", prelude, true) then
    local _, err, line = m:status()
    return false, "Game Kit: " .. err, line
  end
  code = code or c.code
  if c.lang == "blocks" then
    -- blocks become Python first; c.compiled keeps the line -> block map for errors
    local program = type(code) == "table" and code or json.decode(code)
    if type(program) ~= "table" then return false, "main.blocks is broken" end
    local result, key, block = compile.run(program, c.info.title)
    if not result then return false, i18n.t(key), nil, block end
    c.compiled, code = result, result.code
  end
  if not m:load(c.lang == "blocks" and "python" or c.lang, code) then
    local _, err, line = m:status()
    return false, err, line
  end
  return true
end

-- 32 for carts that ask for the KITE-32 ("machine": "kite32" in cart.json), else 16.
function cart.model(c) return c.info.machine == "kite32" and 32 or 16 end

-- Where a cart's own save data (save()/load()) lives in the player's files.
function cart.save_path(c) return "saves/" .. c.id:gsub("^my_", "") .. ".json" end

-- After a frame: keep what the cart saved. Returns true when something was written.
function cart.persist(m, c)
  if not m:save_dirty() or not c.id then return false end
  return bs.user_write(cart.save_path(c), json.encode(m:global("_save") or {}))
end

-- Save every file of the cart into the player's folder (samples become "my_<name>").
function cart.save_code(c, code)
  if c.source ~= "user" then c.id, c.source = "my_" .. c.id, "user" end
  local base = "carts/" .. c.id .. "/"
  if c.sheet then c.sprites = bs.png_encode(c.sheet) end
  if c.sprites then
    c.info.sprites = c.info.sprites or "sprites.png"
    bs.user_write(base .. c.info.sprites, c.sprites)
  end
  for name, level in pairs(c.levels) do bs.user_write(base .. "levels/" .. name .. ".json", json.encode(level)) end
  for name, bytes in pairs(c.voxel_files or {}) do bs.user_write(base .. "voxels/" .. name .. ".vox", bytes) end
  bs.user_write(base .. "cart.json", json.encode(c.info))
  c.code = code
  c.dirty = false
  return bs.user_write(base .. c.code_file, code)
end

return cart
