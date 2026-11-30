-- Procedural pixel art for the sample library: tiles, creatures (with a second animation frame)
-- and items, in ten themes. Colours are KITE palette indices so sprites fit every cart.
local noise = require("lib.noise")
local px = {}

-- Ten themes: name, ground colours, wall colours, creature colours, accent.
px.themes = {
  { name = "dungeon", ground = { 5, 21, 5 }, wall = { 6, 13, 5 }, mob = { { 11, 3 }, { 8, 2 }, { 13, 1 } }, accent = 9 },
  { name = "forest", ground = { 3, 27, 3 }, wall = { 4, 20, 16 }, mob = { { 26, 3 }, { 9, 4 }, { 14, 2 } }, accent = 10 },
  { name = "space", ground = { 17, 1, 17 }, wall = { 13, 6, 5 }, mob = { { 12, 28 }, { 14, 2 }, { 11, 19 } }, accent = 7 },
  { name = "ocean", ground = { 12, 28, 12 }, wall = { 15, 23, 22 }, mob = { { 14, 8 }, { 10, 9 }, { 12, 1 } }, accent = 7 },
  { name = "candy", ground = { 14, 15, 14 }, wall = { 8, 24, 2 }, mob = { { 12, 28 }, { 10, 9 }, { 11, 27 } }, accent = 7 },
  { name = "city", ground = { 6, 22, 6 }, wall = { 13, 5, 21 }, mob = { { 8, 24 }, { 12, 1 }, { 9, 25 } }, accent = 10 },
  { name = "spooky", ground = { 21, 18, 21 }, wall = { 13, 29, 2 }, mob = { { 7, 6 }, { 11, 19 }, { 9, 25 } }, accent = 26 },
  { name = "desert", ground = { 15, 31, 9 }, wall = { 4, 20, 25 }, mob = { { 3, 19 }, { 8, 24 }, { 22, 4 } }, accent = 10 },
  { name = "ice", ground = { 7, 6, 12 }, wall = { 12, 28, 1 }, mob = { { 12, 1 }, { 7, 6 }, { 13, 29 } }, accent = 14 },
  { name = "volcano", ground = { 20, 16, 4 }, wall = { 16, 5, 21 }, mob = { { 9, 8 }, { 25, 24 }, { 10, 9 } }, accent = 8 },
}

px.tile_names = { "ground", "path", "wall", "water", "exit" }
px.mob_names = { "blob", "bug", "ghost", "beast", "boss" }
px.item_names = { "coin", "gem", "potion", "key", "boots", "hero" }

local function grid(fill)
  local g = {}
  for y = 0, 15 do
    g[y] = {}
    for x = 0, 15 do g[y][x] = fill end
  end
  return g
end

local function tile(theme, kind, seed)
  local f = noise.fbm(seed, 4, 2)
  local g = grid(-1)
  for y = 0, 15 do
    for x = 0, 15 do
      local n = f(x / 16, y / 16)
      local c = theme.ground[n < 0.4 and 1 or (n < 0.6 and 2 or 3)]
      if kind == "path" then c = (x * 7 + y * 3) % 11 == 0 and theme.accent or theme.ground[2] end
      if kind == "wall" then
        c = theme.wall[((y // 4) + (x // 8 + (y // 4) % 2)) % 2 + 1]
        if y % 4 == 3 or (x + (y // 4) % 2 * 4) % 8 == 7 then c = theme.wall[3] end
      end
      if kind == "water" then c = (math.sin(x * 0.8 + y * 0.4) > 0.6) and 7 or (n < 0.5 and 12 or 28) end
      if kind == "exit" then
        local edge = x == 2 or x == 13 or y == 2
        c = (x > 2 and x < 13 and y > 2) and 0 or (edge and theme.accent or c)
      end
      g[y][x] = c
    end
  end
  return g
end

-- Symmetric creature: random left half mirrored, outline, two eyes. Frame 2 squashes by one row.
local function creature(theme, idx, seed, frame)
  local r = noise.rng(seed)
  local body, shade = theme.mob[(idx - 1) % 3 + 1][1], theme.mob[(idx - 1) % 3 + 1][2]
  local g = grid(-1)
  local big = idx == 5
  local top = big and 1 or 4
  for y = top, 14 do
    for x = 2, 7 do
      local edge = (y - top) / (14 - top)
      local p = 0.55 + (1 - math.abs(edge - 0.55)) * 0.35 - (7 - x) * 0.05
      if r() < p then
        local c = (r() < 0.25) and shade or body
        g[y][x] = c
        g[y][15 - x] = c
      end
    end
  end
  local eye_y = top + (big and 4 or 3)
  for _, ex in ipairs({ 5, 10 }) do g[eye_y][ex] = 7; g[eye_y + 1][ex] = 0 end
  if big then g[top][4], g[top][11] = theme.accent, theme.accent end -- crown
  if frame == 2 then -- squash: move everything down one row
    for y = 15, 1, -1 do for x = 0, 15 do g[y][x] = g[y - 1][x] end end
    for x = 0, 15 do g[0][x] = -1 end
  end
  for y = 0, 15 do g[y][0], g[y][15] = -1, -1 end
  return g
end

local ITEMS = {
  coin = { "......aaaa......", ".....aa99aa.....", "....aa9aa9aa....", "....a9aaaa9a....", "....a9aaaa9a....",
           "....aa9aa9aa....", ".....aa99aa.....", "......aaaa......" },
  gem = { ".......77.......", "......7cc7......", ".....7cccc7.....", "....7cccccc7....", "....1cccccc1....",
          ".....1cccc1.....", "......1cc1......", ".......11......." },
  potion = { "......4444......", ".......77.......", ".......77.......", "......7887......", ".....788887.....",
             ".....788e87.....", ".....788887.....", "......7777......" },
  key = { "....aaa.........", "...a...a........", "...a...aaaaaaaa.", "...a...a...a.a..", "....aaa.........",
          "................", "................", "................" },
  hero = { "......4444......", ".....4ffff4.....", ".....f0ff0f.....", "......f88f......", ".....cccccc.....",
           "....fccccccf....", ".....111111.....", ".....44..44....." },
  boots = { "....88....88....", "....88....88....", "....88....88....", "....888...888...", "....8888..8888..",
            "...88888.88888..", "...77777.77777..", "................" },
}

-- recolor: optional {from = to} palette swaps for item variants
local function item(theme, name, recolor)
  local g = grid(-1)
  for y, row in ipairs(ITEMS[name]) do
    for x = 1, 16 do
      local ch = row:sub(x, x)
      if ch ~= "." then
        local c = tonumber(ch, 32)
        if name == "gem" and ch == "c" then c = theme.accent end
        if recolor and recolor[c] then c = recolor[c] end
        g[y + 3][x - 1] = c
      end
    end
  end
  return g
end

-- Item colour variants: name, base item, palette swaps.
px.item_variants = {
  { "silver_coin", "coin", { [10] = 6, [9] = 5 } }, { "red_coin", "coin", { [10] = 8, [9] = 2 } },
  { "blue_gem", "gem", { [12] = 12 }, 12 }, { "green_gem", "gem", {}, 11 }, { "pink_gem", "gem", {}, 14 },
  { "red_potion", "potion", { [8] = 8, [14] = 14 } }, { "blue_potion", "potion", { [8] = 12, [14] = 28 } },
  { "green_potion", "potion", { [8] = 11, [14] = 27 } }, { "gold_key", "key", {} }, { "silver_key", "key", { [10] = 6 } },
  { "red_boots", "boots", { [8] = 8, [7] = 2 } },
}

-- Props: small symmetric objects built from simple shapes. Each draws into grid g with theme colours.
local function disc(g, cx, cy, rx, ry, c)
  for y = 0, 15 do for x = 0, 15 do
    if ((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2 <= 1 then g[y][x] = c end
  end end
end
local function box(g, x0, y0, x1, y1, c)
  for y = y0, y1 do for x = x0, x1 do if x >= 0 and x < 16 and y >= 0 and y < 16 then g[y][x] = c end end end
end

px.props = {
  rock = function(g, t) disc(g, 7.5, 11, 6, 4, t.wall[3]); disc(g, 6.5, 10, 4, 3, t.wall[1]) end,
  bush = function(g, t) disc(g, 7.5, 10, 6, 5, t.mob[1][2]); disc(g, 6, 9, 3, 3, t.mob[1][1]) end,
  crate = function(g, t) box(g, 3, 5, 12, 14, t.wall[1]); box(g, 3, 5, 12, 5, t.wall[3]); box(g, 3, 9, 12, 9, t.wall[3])
                         box(g, 3, 14, 12, 14, t.wall[3]); box(g, 3, 5, 3, 14, t.wall[3]); box(g, 12, 5, 12, 14, t.wall[3]) end,
  barrel = function(g, t) disc(g, 7.5, 9.5, 4.5, 5.5, 4); box(g, 3, 6, 12, 6, 5); box(g, 3, 12, 12, 12, 5) end,
  flower = function(g, t) box(g, 7, 9, 8, 14, 3); disc(g, 7.5, 6.5, 3, 3, t.accent); disc(g, 7.5, 6.5, 1, 1, 10) end,
  mushroom = function(g, t) box(g, 6, 9, 9, 14, 7); disc(g, 7.5, 7, 6, 3.5, 8); g[5][5], g[6][10], g[7][7] = 7, 7, 7 end,
  chest = function(g, t) box(g, 2, 7, 13, 14, 4); box(g, 2, 7, 13, 9, 20); box(g, 7, 9, 8, 11, 10) end,
  sign = function(g, t) box(g, 7, 9, 8, 15, 4); box(g, 2, 3, 13, 9, 15); box(g, 4, 5, 11, 5, 5); box(g, 4, 7, 9, 7, 5) end,
  lamp = function(g, t) box(g, 7, 6, 8, 15, 5); disc(g, 7.5, 4, 3, 3, 10); disc(g, 7.5, 4, 1.5, 1.5, 7) end,
  pillar = function(g, t) box(g, 5, 2, 10, 15, t.wall[1]); box(g, 4, 2, 11, 3, t.wall[3]); box(g, 4, 14, 11, 15, t.wall[3]) end,
  fence = function(g, t) box(g, 2, 5, 3, 15, 4); box(g, 12, 5, 13, 15, 4); box(g, 0, 7, 15, 8, 4); box(g, 0, 11, 15, 12, 4) end,
  crystal = function(g, t) for y = 2, 14 do local w = math.floor(6 - math.abs(y - 8) * 0.8); box(g, 8 - w, y, 7 + w, y, t.accent) end
                           box(g, 7, 4, 7, 12, 7) end,
  torch = function(g, t) box(g, 7, 7, 8, 15, 4); disc(g, 7.5, 5, 2.5, 3.5, 9); disc(g, 7.5, 5.5, 1.2, 1.8, 10) end,
  heart = function(g, t) disc(g, 5, 6, 3, 3, 8); disc(g, 10, 6, 3, 3, 8); for y = 7, 13 do local w = 13 - y; box(g, 7 - w, y, 8 + w, y, 8) end end,
  star = function(g, t) disc(g, 7.5, 8, 3, 3, 10); box(g, 7, 1, 8, 14, 10); box(g, 1, 6, 14, 7, 10); g[7][7] = 7 end,
  shield = function(g, t) box(g, 3, 2, 12, 9, 12); for y = 10, 14 do local w = 14 - y; box(g, 7 - w, y, 8 + w, y, 12) end; box(g, 7, 3, 8, 12, 10) end,
  bag = function(g, t) disc(g, 7.5, 10, 5, 4.5, 4); box(g, 6, 3, 9, 6, 4); box(g, 5, 5, 10, 5, 10) end,
  cloud = function(g, t) disc(g, 5, 9, 4, 3, 7); disc(g, 10, 8, 4, 4, 7); disc(g, 7.5, 10, 6, 2.5, 6) end,
  door = function(g, t) box(g, 3, 1, 12, 15, 4); box(g, 4, 2, 11, 15, 20); g[9][10] = 10 end,
  ladder = function(g, t) box(g, 3, 0, 4, 15, 4); box(g, 11, 0, 12, 15, 4); for y = 1, 15, 3 do box(g, 3, y, 12, y, 4) end end,
  flag = function(g, t) box(g, 3, 1, 4, 15, 5); for y = 2, 8 do box(g, 5, y, 5 + (8 - math.abs(y - 5)), y, t.accent) end end,
  trophy = function(g, t) disc(g, 7.5, 5, 4.5, 4, 10); box(g, 7, 9, 8, 12, 10); box(g, 4, 13, 11, 14, 9) end,
  balloon = function(g, t) disc(g, 7.5, 6, 4.5, 5.5, t.accent); box(g, 7, 12, 7, 15, 6); g[3][6] = 7 end,
  wand = function(g, t) for i = 2, 13 do g[i][15 - i] = 4 end; disc(g, 12, 3, 2, 2, 10); g[3][12] = 7 end,
  bridge = function(g, t) box(g, 0, 8, 15, 11, 4); for x = 0, 15, 3 do box(g, x, 6, x, 12, 20) end end,
  stump = function(g, t) disc(g, 7.5, 11, 5.5, 4, 4); disc(g, 7.5, 9, 5.5, 2, 15); disc(g, 7.5, 9, 2, 1, 4) end,
  well = function(g, t) box(g, 3, 9, 12, 15, t.wall[1]); box(g, 4, 9, 11, 10, 1); box(g, 3, 2, 4, 9, 4); box(g, 11, 2, 12, 9, 4); box(g, 2, 1, 13, 2, 20) end,
  pot = function(g, t) disc(g, 7.5, 10, 5, 4.5, 25); box(g, 5, 4, 10, 6, 25); box(g, 4, 4, 11, 4, 4) end,
  snowman = function(g, t) disc(g, 7.5, 11, 4.5, 4, 7); disc(g, 7.5, 5, 3, 3, 7); g[4][6], g[4][9], g[6][7] = 0, 0, 9 end,
  cactus = function(g, t) box(g, 6, 2, 9, 15, 3); box(g, 2, 6, 4, 10, 3); box(g, 2, 10, 6, 11, 3); box(g, 11, 4, 13, 8, 3); box(g, 9, 8, 13, 9, 3) end,
}
px.prop_names = {}
for name in pairs(px.props) do px.prop_names[#px.prop_names + 1] = name end
table.sort(px.prop_names)

function px.prop(theme, name)
  local g = grid(-1)
  px.props[name](g, theme)
  return g
end

-- Cells of one theme sheet (8 columns): row 0 tiles, row 1 creatures, row 2 creature frame 2, row 3 items.
function px.theme_cells(t, seed)
  local cells, index = {}, { sprites = {}, anims = {} }
  for i, k in ipairs(px.tile_names) do
    cells[i - 1] = tile(t, k, seed + i)
    index.sprites[#index.sprites + 1] = { name = k, cell = i - 1 }
  end
  for i, k in ipairs(px.mob_names) do
    cells[8 + i - 1] = creature(t, i, seed + 100 + i, 1)
    cells[16 + i - 1] = creature(t, i, seed + 100 + i, 2)
    index.sprites[#index.sprites + 1] = { name = k, cell = 8 + i - 1 }
    index.sprites[#index.sprites + 1] = { name = k .. "_2", cell = 16 + i - 1 }
    index.anims[#index.anims + 1] = { name = k, frames = { 8 + i - 1, 16 + i - 1 }, fps = 4 }
  end
  for i, k in ipairs(px.item_names) do
    cells[24 + i - 1] = item(t, k)
    index.sprites[#index.sprites + 1] = { name = k, cell = 24 + i - 1 }
  end
  -- v1.0 library: rows 4+ (the first four rows keep their places for older carts)
  local cell = 32
  local function put(name, g) cells[cell] = g; index.sprites[#index.sprites + 1] = { name = name, cell = cell }; cell = cell + 1 end
  for _, k in ipairs({ "ground", "path", "wall", "water" }) do
    for v = 2, 3 do put(k .. "_" .. v, tile(t, k, seed + 50 + v * 7 + #k)) end
  end
  local letters = { "b", "c", "d" }
  for i, k in ipairs(px.mob_names) do
    for v, l in ipairs(letters) do
      local s = seed + 300 + i * 10 + v
      local f1, f2 = cell, cell + 1
      put(k .. "_" .. l, creature(t, i, s, 1))
      put(k .. "_" .. l .. "_2", creature(t, i, s, 2))
      index.anims[#index.anims + 1] = { name = k .. "_" .. l, frames = { f1, f2 }, fps = 4 }
    end
  end
  for _, v in ipairs(px.item_variants) do
    local rc = {}
    for a, b in pairs(v[3]) do rc[a] = b end
    local tt = v[4] and setmetatable({ accent = v[4] }, { __index = t }) or t
    put(v[1], item(tt, v[2], rc))
  end
  for _, name in ipairs(px.prop_names) do put(name, px.prop(t, name)) end
  return cells, index
end

px.SHEET_ROWS = 14

px.palette = {
  0x000000, 0x1D2B53, 0x7E2553, 0x008751, 0xAB5236, 0x5F574F, 0xC2C3C7, 0xFFF1E8,
  0xFF004D, 0xFFA300, 0xFFEC27, 0x00E436, 0x29ADFF, 0x83769C, 0xFF77A8, 0xFFCCAA,
  0x291814, 0x111D35, 0x422136, 0x125359, 0x742F29, 0x49333B, 0xA28879, 0xF3EF7D,
  0xBE1250, 0xFF6C24, 0xA8E72E, 0x00B543, 0x065AB5, 0x754665, 0xFF6E59, 0xFF9D81 }

-- Render cells (index -> 16x16 grid of palette indices, -1 transparent) into a 128 x 16*rows texture.
function px.sheet(cells, rows)
  local t = bs.texture_new(128, 16 * rows)
  for cell, g in pairs(cells) do
    local ox, oy = (cell % 8) * 16, (cell // 8) * 16
    if cell >= rows * 8 then goto next end
    for y = 0, 15 do
      for x = 0, 15 do
        local c = g[y][x]
        if c >= 0 then bs.texture_set(t, ox + x, oy + y, px.palette[c + 1] << 8 | 0xFF) end
      end
    end
    ::next::
  end
  return t
end

return px
