-- First-person player: walking, looking, jumping and collision against axis-aligned boxes.
local util = require("lib.util")

local player = {}
player.__index = player

local RADIUS, HEIGHT, EYE = 0.25, 1.35, 1.25 -- a kid-sized player
local SPEED, GRAVITY, JUMP = 2.6, 18.0, 5.2

function player.new(x, y, z, yaw)
  return setmetatable({ x = x, y = y, z = z, yaw = yaw or 0, pitch = 0, vy = 0, on_ground = false }, player)
end

function player:eye()
  return self.x, self.y + EYE, self.z
end

-- Unit view direction.
function player:forward()
  local cp = math.cos(self.pitch)
  return { x = math.sin(self.yaw) * cp, y = -math.sin(self.pitch), z = -math.cos(self.yaw) * cp }
end

local function overlaps(self, b)
  return self.x + RADIUS > b.min.x and self.x - RADIUS < b.max.x
     and self.z + RADIUS > b.min.z and self.z - RADIUS < b.max.z
     and self.y + HEIGHT > b.min.y and self.y < b.max.y
end

-- Move along one axis and push out of any solid box we end up inside.
local function move_axis(self, axis, delta, boxes)
  self[axis] = self[axis] + delta
  for _, b in ipairs(boxes) do
    if b.solid ~= false and overlaps(self, b) then
      if axis == "y" then
        if delta < 0 then self.y = b.max.y; self.on_ground = true else self.y = b.min.y - HEIGHT end
        self.vy = 0
      elseif delta > 0 then
        self[axis] = b.min[axis] - RADIUS - 1e-4
      else
        self[axis] = b.max[axis] + RADIUS + 1e-4
      end
    end
  end
end

function player:update(dt, input, boxes)
  local lx, ly = input.look(dt)
  self.yaw = self.yaw + lx
  self.pitch = util.clamp(self.pitch + ly, -1.45, 1.45)
  local mx, my = input.move()
  local s, c = math.sin(self.yaw), math.cos(self.yaw)
  local dx, dz = (s * my + c * mx) * SPEED * dt, (-c * my + s * mx) * SPEED * dt
  if input.pressed("jump") and self.on_ground then self.vy = JUMP end
  self.vy = self.vy - GRAVITY * dt
  self.on_ground = false
  move_axis(self, "x", dx, boxes)
  move_axis(self, "z", dz, boxes)
  move_axis(self, "y", self.vy * dt, boxes)
end

-- Nearest interactive box the player looks at within reach, and its distance.
function player:look_target(boxes, reach)
  local ex, ey, ez = self:eye()
  local o, d = { x = ex, y = ey, z = ez }, self:forward()
  local best, best_t = nil, reach
  for _, b in ipairs(boxes) do
    local t = util.ray_box(o, d, b.min, b.max)
    if t and t <= best_t then
      best, best_t = b, t
    end
  end
  if best and best.interact then return best, best_t end
  return nil
end

return player
