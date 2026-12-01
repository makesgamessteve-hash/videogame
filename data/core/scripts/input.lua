-- Maps devices to named actions. Bindings are plain data so mods can change them.
local input = {}

input.bindings = {
  forward  = { keys = { "W", "Up" } },
  back     = { keys = { "S", "Down" } },
  left     = { keys = { "A", "Left" } },
  right    = { keys = { "D", "Right" } },
  jump     = { keys = { "Space" }, pad = { "a" } },
  interact = { keys = { "E", "Return" }, pad = { "x" }, mouse = { 1 } },
  language = { keys = { "F2" } },
  release  = { keys = { "Escape" }, pad = { "start" } },
  kite_a   = { keys = { "Z", "Space" }, pad = { "a" } },
  kite_b   = { keys = { "X" }, pad = { "b" } },
  kite_c   = { keys = { "C" }, pad = { "y" } },
  kite_d   = { keys = { "V" }, pad = { "leftshoulder" } },
  kite_start = { keys = { "Return" }, pad = { "rightshoulder" } },
}
input.look_speed = { mouse = 0.0025, pad = 2.5, touch = 0.012 }

-- On-screen controls write here (see touch.lua); cleared every step.
input.virtual = { move_x = 0, move_y = 0, look_x = 0, look_y = 0, down = {}, pressed = {} }

local function any(list, fn)
  for _, v in ipairs(list or {}) do
    if fn(v) then return true end
  end
  return false
end

function input.down(action)
  local b = input.bindings[action]
  return input.virtual.down[action] == true
      or any(b.keys, bs.key_down) or any(b.pad, bs.pad_down) or any(b.mouse, bs.mouse_down)
end

function input.pressed(action)
  local b = input.bindings[action]
  return input.virtual.pressed[action] == true
      or any(b.keys, bs.key_pressed) or any(b.pad, bs.pad_pressed) or any(b.mouse, bs.mouse_pressed)
end

local function key_axis(neg, pos)
  return (input.down(pos) and 1 or 0) - (input.down(neg) and 1 or 0)
end

-- Movement in -1..1 (x = strafe right, y = forward), length clamped to 1.
function input.move()
  local x = key_axis("left", "right") + bs.pad_axis("leftx") + input.virtual.move_x
  local y = key_axis("back", "forward") - bs.pad_axis("lefty") + input.virtual.move_y
  local len = math.sqrt(x * x + y * y)
  if len > 1 then x, y = x / len, y / len end
  return x, y
end

-- Look change in radians for this step (x = yaw right, y = pitch down).
function input.look(dt)
  local settings = require("settings")
  local _, _, mdx, mdy = bs.mouse()
  local s, k = input.look_speed, settings.get("look")
  local rx = bs.pad_axis("rightx")
  if bs.xr_active() and settings.get("snap_turn") then -- VR comfort: one 30 degree step per flick of the stick
    local flick = math.abs(rx) > 0.6
    rx = flick and not input.snapped and (rx > 0 and 1 or -1) * math.pi / 6 / (s.pad * k * dt) or 0
    input.snapped = flick
  end
  local x = (mdx * s.mouse + rx * s.pad * dt + input.virtual.look_x * s.touch) * k
  local y = (mdy * s.mouse + bs.pad_axis("righty") * s.pad * dt + input.virtual.look_y * s.touch) * k
  return x, settings.get("invert") and -y or y
end

function input.end_step()
  local v = input.virtual
  v.move_x, v.move_y, v.look_x, v.look_y = 0, 0, 0, 0
  v.pressed = {}
end

-- Name of the first key bound to an action, for prompts like "E: Use".
function input.key_label(action)
  if bs.last_device() == "gamepad" then return (input.bindings[action].pad or { "?" })[1]:upper() end
  return input.bindings[action].keys[1]
end

return input
