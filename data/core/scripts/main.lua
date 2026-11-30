-- Byte Storm entry point. The engine calls update(dt) at a fixed 60 Hz and draw() every frame.
local game = {}

local cube = bs.mesh_cube(0.5)
local angle = 0

function game.update(dt)
  angle = angle + dt * 0.8
end

function game.draw()
  bs.clear(0.05, 0.06, 0.10)
  bs.camera(0, 1.2, 3, 0, 0, 0, 60)
  bs.light(-0.5, -1, -0.4, 1.0, 0.9, 0.75, 0.10, 0.12, 0.20)
  bs.draw(cube, 0, 0, 0, angle, angle * 0.6, 1, 0.95, 0.55, 0.20)
end

function game.angle()
  return angle
end

return game
