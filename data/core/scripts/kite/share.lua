-- Sharing carts: one .kitecart file (JSON) holds every file of a cart. Exports go to the player's
-- "exports" folder (and download in the browser); files dropped into "imports" can be installed.
-- Imported files come from anywhere, so everything is checked before it is written.
local json = require("lib.json")
local base64 = require("lib.base64")
local cart = require("kite.cart")

local share = { MAX_FILES = 64, MAX_BYTES = 4 * 1024 * 1024 }

-- All files of a cart (with `code` as its program text), keyed by path inside the cart folder.
function share.files(c, code)
  local files = { ["cart.json"] = json.encode(c.info), [c.code_file] = code or c.code }
  if c.sheet then c.sprites = bs.png_encode(c.sheet) end
  if c.sprites then files[c.info.sprites or "sprites.png"] = c.sprites end
  for name, level in pairs(c.levels or {}) do files["levels/" .. name .. ".json"] = json.encode(level) end
  for name, bytes in pairs(c.voxel_files or {}) do files["voxels/" .. name .. ".vox"] = bytes end
  return files
end

function share.pack(c, code)
  local out = {}
  for path, bytes in pairs(share.files(c, code)) do out[path] = base64.encode(bytes) end
  return json.encode({ kitecart = 1, id = c.id:gsub("^my_", ""), title = c.info.title or c.id, files = out })
end

local function path_ok(p)
  return type(p) == "string" and #p <= 96 and p:match("^[a-z0-9_][a-z0-9_.%-/]*$") ~= nil and not p:find("..", 1, true)
         and not p:find("//", 1, true)
end

-- Check a .kitecart text. Returns {id, title, files = {path = bytes}} or nil, reason.
function share.unpack(text)
  if type(text) ~= "string" or #text > share.MAX_BYTES * 2 then return nil, "too_big" end
  local ok, t = pcall(json.decode, text)
  if not ok or type(t) ~= "table" or t.kitecart ~= 1 or type(t.files) ~= "table" then return nil, "not_a_cart" end
  if type(t.id) ~= "string" or not t.id:match("^[a-z0-9_]+$") or #t.id > 32 then return nil, "bad_name" end
  local files, count, total = {}, 0, 0
  for path, data in pairs(t.files) do
    if not path_ok(path) then return nil, "bad_name" end
    local bytes = base64.decode(data)
    if not bytes then return nil, "not_a_cart" end
    count, total = count + 1, total + #bytes
    if count > share.MAX_FILES or total > share.MAX_BYTES then return nil, "too_big" end
    files[path] = bytes
  end
  local okj, info = pcall(json.decode, files["cart.json"] or "")
  if not okj or type(info) ~= "table" or not cart.FILES[info.language] then return nil, "not_a_cart" end
  return { id = t.id, title = type(t.title) == "string" and t.title:sub(1, 40) or t.id, files = files }
end

-- Install a checked cart into the player's carts under a free name. Returns the id.
function share.install(pack)
  local taken = {}
  for _, e in ipairs(cart.list()) do taken[e.id] = true end
  local id, n = pack.id, 1
  while taken[id] do n = n + 1; id = pack.id .. "_" .. n end
  for path, bytes in pairs(pack.files) do bs.user_write("carts/" .. id .. "/" .. path, bytes) end
  return id
end

-- Write the cart to exports/<id>.kitecart and offer it as a download where there is one.
function share.export(c, code)
  local name = "exports/" .. c.id:gsub("^my_", "") .. ".kitecart"
  if not bs.user_write(name, share.pack(c, code)) then return nil end
  bs.offer_file(name)
  return name
end

-- .kitecart files waiting in the imports folder.
function share.imports()
  local out = {}
  for _, f in ipairs(bs.user_list("imports")) do if f:match("%.kitecart$") then out[#out + 1] = f end end
  return out
end

-- Install imports/<file>; on success the file is removed. Returns id or nil, reason.
function share.import(file)
  local pack, err = share.unpack(bs.user_read("imports/" .. file))
  if not pack then return nil, err end
  local id = share.install(pack)
  bs.user_remove("imports/" .. file)
  require("story").event("imported")
  return id
end

return share
