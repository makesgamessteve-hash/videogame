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

local function item(theme, name)
  local g = grid(-1)
  for y, row in ipairs(ITEMS[name]) do
    for x = 1, 16 do
      local ch = row:sub(x, x)
      if ch ~= "." then
        local c = tonumber(ch, 32)
        if name == "gem" and ch == "c" then c = theme.accent end
        g[y + 3][x - 1] = c
      end
    end
  end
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
  return cells, index
end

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
    for y = 0, 15 do
      for x = 0, 15 do
        local c = g[y][x]
        if c >= 0 then bs.texture_set(t, ox + x, oy + y, px.palette[c + 1] << 8 | 0xFF) end
      end
    end
  end
  return t
end

return px
