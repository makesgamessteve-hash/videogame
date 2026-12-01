# KITE-32 Tour: the two 3D chips of the KITE-32. Press A to switch between them.
import math

# --- the raycaster chip: a map of letters, seen in first person ---
r3_tile("#", 2, -1, -1)          # walls use sprite 2
r3_tile(".", -1, 0, 1)           # floor sprite 0, ceiling sprite 1
r3_tile("D", 4, 0, 1, True)      # a sliding door
r3_map(["##########",
        "#........#",
        "#..##....#",
        "#..#..D..#",
        "#.....#..#",
        "##########"])
r3_sky(1, 5)
r3_fog(0, 9)
x = 1.5
y = 1.5
angle = 0.5
door = 0.0

# --- the vector chip: a little ship made of triangles ---
ship = v3_mesh()
nose = v3_vert(ship, 0, 0, 2)
left = v3_vert(ship, -1.5, 0, -1)
right = v3_vert(ship, 1.5, 0, -1)
top = v3_vert(ship, 0, 0.6, -0.8)
v3_face(ship, nose, top, left, 12)
v3_face(ship, nose, right, top, 28)
v3_face(ship, left, top, right, 9)
v3_face(ship, nose, left, right, 5)
stars = []
for i in range(80):
    stars.append([randint(-30, 30), randint(-20, 20), randint(5, 60)])
yaw = 0.0
pitch = 0.0
mode = 0
t = 0


def walk():
    global x, y, angle, door
    if btn(LEFT):
        angle -= 0.05
    if btn(RIGHT):
        angle += 0.05
    step = 0
    if btn(UP):
        step = 0.06
    if btn(DOWN):
        step = -0.06
    nx = x + math.cos(angle) * step
    ny = y + math.sin(angle) * step
    if not r3_solid(nx, y):
        x = nx
    if not r3_solid(x, ny):
        y = ny
    # the door opens by itself when you come close
    if abs(x - 6.5) + abs(y - 3.5) < 2.5:
        door = min(1, door + 0.03)
    else:
        door = max(0, door - 0.03)
    r3_door(6, 3, door)


def fly():
    global yaw, pitch
    if btn(LEFT):
        yaw -= 0.04
    if btn(RIGHT):
        yaw += 0.04
    if btn(UP):
        pitch += 0.03
    if btn(DOWN):
        pitch -= 0.03


def update():
    global mode, t
    t += 1
    if btnp(A):
        mode = 1 - mode
    if mode == 0:
        walk()
    else:
        fly()


def draw():
    if mode == 0:
        r3_cam(x, y, angle, 0.5, 0)
        r3_sprite(4.5, 3.5, 8, 0.7, 0)
        r3_draw()
        text(tr("walk"), 4, SCREEN_H - 12, 7)
    else:
        cls(0)
        v3_cam(0, 0, -7, 0, 0, 0)
        for s in stars:
            v3_point(s[0], s[1], s[2], 7)
        v3_draw(ship, 0, 0, 0, yaw + t * 0.01, pitch, math.sin(t * 0.03) * 0.4, 1.5)
        v3_render()
        text(tr("fly"), 4, SCREEN_H - 12, 7)
