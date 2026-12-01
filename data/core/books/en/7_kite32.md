# The KITE-32

The KITE-32 is the big brother of the KITE-16. Big games use it: farms, dungeons, space fights. A cart asks for it with "machine": "kite32" in cart.json.

## What is bigger

- The screen is 320 by 180 pixels.
- There are 64 colours, and pal changes any of them.
- It is five times as fast.
- Three more buttons: C, D and START, and the mouse.
- Games can remember things with save and load.

```python
pal(40, 0xFFAA00)
cls(40)
best = load("best", 0)
save("best", best + 1)
print(best)
```

## Big sprites

spr can draw a sprite that is several cells wide and high. sspr takes any part of the sprite sheet and stretches it.

```python
cls(1)
spr(0, 10, 10, False, 2, 2)
sspr(0, 0, 16, 16, 60, 10,
     48, 48)
```

## The mouse

mouse_x and mouse_y say where the mouse is. mouse_btn(0) is the left button, mouse_btnp only in the first frame.

```python
def draw():
    cls(0)
    x = mouse_x()
    y = mouse_y()
    circ(x, y, 4, 7)
    if mouse_btn(0):
        pset(x, y, 8)
```

## Two languages

tr finds the text for the player's language in the cart's "strings". GORE is False when the player switched blood off in Settings, so always ask first.

```python
print(tr("hello"))
if GORE:
    print("splat!")
```

## The raycaster chip

This chip draws a map of letters in first person, like old shooters. r3_tile says what each letter looks like: wall, floor and ceiling sprites, and if it is a door.

```python
r3_tile("#", 2, -1, -1)
r3_tile(".", -1, 0, 1)
r3_map(["#####",
        "#...#",
        "#####"])
r3_cam(1.5, 1.5, 0)
r3_draw()
```

## Walking around

r3_solid tells you if a spot is inside a wall. r3_ray measures how far you can see, which is great for shooting. r3_sprite puts monsters and treasure into the world.

```python
r3_tile("#", 2, -1, -1)
r3_map(["####", "#..#",
        "####"])
d = r3_ray(1.5, 1.5, 0)
print(d, r3_solid(0, 0))
r3_sprite(2.5, 1.5, 8)
r3_draw()
```

## The vector chip

This chip draws your own 3D models. A mesh is a list of corners (v3_vert) and triangles between them (v3_face). Go around each triangle counter-clockwise as seen from outside.

```python
s = v3_mesh()
a = v3_vert(s, 0, 1, 0)
b = v3_vert(s, -1, -1, 0)
c = v3_vert(s, 1, -1, 0)
v3_face(s, a, b, c, 12)
v3_cam(0, 0, -4)
v3_draw(s, 0, 0, 0)
v3_render()
```

## Lasers and stars

v3_line draws a 3D line and v3_point a single star. v3_sx and v3_sy tell where a point lands on the screen, for aiming boxes.

```python
cls(0)
v3_cam(0, 0, -5)
v3_point(1, 1, 3, 7)
v3_line(0, -1, 0,
        0, -1, 20, 8)
v3_render()
print(v3_sx(0, 0, 0))
```
