-- Graybox bedroom (M1). Units are metres; the room spans x 0..4, z 0..3.5, y 0..2.6.
-- Every entry is an axis-aligned box; interactive boxes name what happens on "interact".
local function box(id, x0, y0, z0, x1, y1, z1, color, extra)
  local b = { id = id, min = { x = x0, y = y0, z = z0 }, max = { x = x1, y = y1, z = z1 }, color = color }
  for k, v in pairs(extra or {}) do b[k] = v end
  return b
end

local wall, wood, dark = { 0.62, 0.66, 0.78 }, { 0.55, 0.38, 0.22 }, { 0.15, 0.16, 0.2 }

local room = {
  spawn = { x = 2.0, y = 0, z = 2.6, yaw = 0 },
  boxes = {
    box("floor", -0.5, -0.2, -0.5, 4.5, 0, 4.0, { 0.42, 0.3, 0.22 }),
    box("ceiling", -0.5, 2.6, -0.5, 4.5, 2.8, 4.0, { 0.85, 0.85, 0.82 }),
    box("wall_n", -0.5, 0, -0.5, 4.5, 2.6, 0, wall),
    box("wall_s", -0.5, 0, 3.5, 4.5, 2.6, 4.0, wall),
    box("wall_w", -0.5, 0, 0, 0, 2.6, 3.5, wall),
    box("wall_e", 4.0, 0, 0, 4.5, 2.6, 3.5, wall),
    box("desk", 1.3, 0, 0, 2.7, 0.75, 0.7, wood),
    box("kite", 1.65, 0.75, 0.1, 2.35, 1.3, 0.55, { 0.9, 0.88, 0.8 }, { interact = "kite", prompt = "prompt.use_kite" }),
    box("kite_screen", 1.72, 0.82, 0.55, 2.28, 1.24, 0.56, { 0.2, 0.9, 0.6 }, { solid = false }),
    box("bed", 2.9, 0, 1.6, 4.0, 0.5, 3.5, { 0.3, 0.45, 0.8 }, { interact = "bed", prompt = "prompt.sleep" }),
    box("shelf", 0, 0, 0.6, 0.35, 1.9, 1.8, wood),
    box("books", 0.05, 1.0, 0.7, 0.38, 1.3, 1.7, { 0.8, 0.3, 0.3 }, { interact = "books", prompt = "prompt.read_books" }),
    box("window", 4.0, 1.0, 0.6, 4.01, 2.0, 1.6, { 0.55, 0.75, 1.0 }, { solid = false }),
    box("rug", 1.2, 0, 1.4, 2.8, 0.01, 2.8, dark, { solid = false }),
  },
  lights = {
    { x = 1.5, y = 1.6, z = 0.4, color = { 1.0, 0.8, 0.5 }, range = 3.5 },     -- desk lamp
    { x = 2.0, y = 0.95, z = 0.9, color = { 0.2, 0.8, 0.5 }, range = 1.8 },     -- KITE screen glow
  },
}

return room
