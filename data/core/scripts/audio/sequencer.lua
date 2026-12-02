-- Plays songs: tracks of notes {step, midi pitch, length in steps} at a tempo of 16th-note steps.
local seq = {}

local DEFAULT = { wave = "square", vol = 0.2, a = 0.01, d = 0.1, s = 0.6, r = 0.1, duty = 0.5 }

function seq.freq(pitch) return 440 * 2 ^ ((pitch - 69) / 12) end

function seq.new(song, instruments)
  return { song = song, inst = instruments or {}, time = 0, step = -1, playing = true }
end

-- Play one note with an instrument definition.
function seq.note(inst, pitch, seconds)
  local i = inst or DEFAULT
  bs.tone({ wave = i.wave or "square", freq = seq.freq(pitch), dur = seconds, vol = i.vol or 0.2,
            a = i.a, d = i.d, s = i.s, r = i.r, duty = i.duty, fm = i.fm, fmdepth = i.fmdepth, lfo = i.lfo,
            lfodepth = i.lfodepth, cutoff = i.cutoff, crush = i.crush, delay = i.delay, reverb = i.reverb })
end

function seq.update(p, dt)
  if not p.playing then return end
  local song = p.song
  local per_sec = (song.bpm or 120) / 60 * 4
  p.time = p.time + dt
  -- the epsilon keeps steps frame-exact: summed 1/60 s ticks land a hair below whole steps
  local target = math.floor(p.time * per_sec + 1e-6)
  while p.step < target do
    p.step = p.step + 1
    local s = p.step % (song.steps or 64)
    for _, track in ipairs(song.tracks or {}) do
      for _, n in ipairs(track.notes or {}) do
        if n[1] == s then seq.note(p.inst[track.instrument], n[2], n[3] / per_sec * 0.9) end
      end
    end
  end
end

function seq.stop(p) p.playing = false end

return seq
