# Music and Sound

Games without sound feel empty. The KITE-16 has a synthesizer: it makes sounds out of waves.

## Waves

- square sounds like old video games
- triangle is softer
- saw is buzzy
- sine is pure like a whistle
- noise is for explosions and drums

## Sound effects

sfx plays a beep: pitch in Hertz, length in seconds and a wave.

```python
sfx(440, 0.2, "square")
sfx(880, 0.1, "triangle")
```

## The Sound app

Make named sounds like jump or coin. Press new to get a fresh idea, mutate to change it a little. Then play it from code with its name, for example sfx("jump").

## Envelope

a, d, s and r shape a sound: attack is how fast it starts, decay how fast it falls, sustain how loud it stays, release how slowly it fades.

## Music

The Music app is a piano roll. Each row is a note, each column a step. Click to add notes. A song has up to four tracks: melody, bass and drums sound great together.

```python
def update():
    if btnp(A):
        sfx(660, 0.1)
```

## Playing a song

A cart plays one of its songs with music, and stops with music().

Music keeps time with the frames: at 60 frames a second, a step lasts 900 / bpm frames. Pick a bpm like 150 (6 frames) or 180 (5 frames) and a rhythm game can count frames to stay on the beat.
