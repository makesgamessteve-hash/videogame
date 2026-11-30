-- Sprite sheets: frames laid out left-to-right in rows; animations play at a fixed rate.
local sprite = {}

-- UV rectangle {u0, v0, u1, v1} of frame index (0-based) in a cols x rows sheet.
function sprite.frame_uv(frame, cols, rows)
  local c, r = frame % cols, (frame // cols) % rows
  return { c / cols, r / rows, (c + 1) / cols, (r + 1) / rows }
end

-- Frame index for an animation {frames = n, fps = f, loop = true|false} at time t (seconds).
function sprite.frame_at(anim, t)
  local f = math.floor(t * anim.fps)
  if anim.loop == false then return math.min(f, anim.frames - 1) end
  return f % anim.frames
end

return sprite
