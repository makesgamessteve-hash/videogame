# Starwing Patrol - a space combat game for the KITE-32, written in KITE Python.
# Fly five missions for the Free Colonies: training, a border patrol, a convoy,
# an asteroid ambush and the attack on the raider carrier.
#
# Arrows: steer.  A: lasers.  B: missile (aim at an enemy until it is locked).
# C: slower.  D: faster.  START: pause.
#
# All the 3D is the KITE-32's vector chip: every ship is a list of corners
# (v3_vert) and triangles (v3_face), and v3_render draws them with light and shade.
import math
import random

# ---------------- vectors: lists of three numbers ----------------
def add(a, b):
    return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]


def sub(a, b):
    return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]


def mul(a, k):
    return [a[0] * k, a[1] * k, a[2] * k]


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def length(a):
    return math.sqrt(dot(a, a))


def norm(a):
    n = length(a)
    if n < 0.000001:
        return [0, 0, 1]
    return mul(a, 1 / n)


def turn(v, toward, k):
    # rotate direction v a little toward another direction
    return norm(add(v, mul(sub(toward, v), k)))


def angles(f, u, r):
    # yaw, pitch and roll for the vector chip from forward, up and right
    yaw = math.atan2(f[0], f[2])
    pitch = math.atan2(f[1], math.sqrt(f[0] * f[0] + f[2] * f[2]))
    roll = math.atan2(r[1], u[1])
    return [yaw, pitch, roll]


# ---------------- models ----------------
def model(points, tris, colors):
    # a mesh from corner points and triangles; each triangle is turned to face outward
    m = v3_mesh()
    c = [0, 0, 0]
    for p in points:
        c = add(c, mul(p, 1 / len(points)))
    for p in points:
        v3_vert(m, p[0], p[1], p[2])
    for i in range(len(tris)):
        t = tris[i]
        a = points[t[0]]
        b = points[t[1]]
        d = points[t[2]]
        n = cross(sub(d, a), sub(b, a))
        mid = mul(add(add(a, b), d), 1 / 3)
        if dot(n, sub(mid, c)) >= 0:
            v3_face(m, t[0], t[1], t[2], colors[i % len(colors)])
        else:
            v3_face(m, t[0], t[2], t[1], colors[i % len(colors)])
    return m


def box_model(w, h, d, colors):
    p = [[-w, -h, -d], [w, -h, -d], [w, h, -d], [-w, h, -d], [-w, -h, d], [w, -h, d], [w, h, d], [-w, h, d]]
    t = [[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1],
         [3, 2, 6], [3, 6, 7], [0, 3, 7], [0, 7, 4], [1, 5, 6], [1, 6, 2]]
    return model(p, t, colors)


FIGHTER = model([[0, 0, 2.2], [-1.6, 0, -1], [1.6, 0, -1], [0, 0.55, -0.8], [0, -0.3, -0.9]],
                [[0, 1, 3], [0, 3, 2], [0, 4, 1], [0, 2, 4], [1, 4, 3], [2, 3, 4]], [24, 8, 52, 53, 33, 34])
BOMBER = model([[0, 0, 2.6], [-2.6, 0, 0], [2.6, 0, 0], [-1.2, 0, -1.6], [1.2, 0, -1.6], [0, 0.8, -0.5], [0, -0.6, -0.5]],
               [[0, 1, 5], [0, 5, 2], [1, 3, 5], [2, 5, 4], [3, 4, 5], [0, 6, 1], [0, 2, 6], [1, 6, 3], [2, 4, 6], [3, 6, 4]],
               [61, 60, 14, 61, 29, 60])
DRONE = model([[0, 1, 0], [0, -1, 0], [1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]],
              [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]], [9, 25, 10, 57])
FREIGHTER = box_model(2.2, 1.6, 5, [50, 49, 51, 50, 49, 48])
MISSILE = model([[0, 0, 1.2], [-0.25, 0, -0.6], [0.25, 0, -0.6], [0, 0.25, -0.6]],
                [[0, 1, 3], [0, 3, 2], [0, 2, 1], [1, 2, 3]], [7, 6])
HULL = box_model(6, 3, 18, [36, 35, 37, 34, 36, 35])
TOWER = box_model(2, 3, 3, [37, 38, 36, 37, 38, 36])
TURRET = model([[0, 1.6, 0], [-1.2, 0, -1.2], [1.2, 0, -1.2], [1.2, 0, 1.2], [-1.2, 0, 1.2]],
               [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 1], [1, 3, 2], [1, 4, 3]], [8, 24, 52])
GENERATOR = model([[0, 2, 0], [0, -2, 0], [1.6, 0, 0], [-1.6, 0, 0], [0, 0, 1.6], [0, 0, -1.6]],
                  [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]], [63, 51, 62])


def rock_model(seed):
    pts = []
    for i in range(12):
        a = i * 2.4 + seed
        b = math.cos(i * 1.7 + seed) * 1.4
        r = 1 + math.sin(i * 3.1 + seed * 2) * 0.25
        pts.append([math.cos(a) * math.cos(b) * r, math.sin(b) * r, math.sin(a) * math.cos(b) * r])
    tris = []
    for i in range(12):
        tris.append([i, (i + 1) % 12, (i + 5) % 12])
        tris.append([i, (i + 7) % 12, (i + 1) % 12])
    return model(pts, tris, [41, 40, 55, 41])


ROCKS = [rock_model(1), rock_model(2), rock_model(3)]

# ---------------- the world ----------------
me = obj()
ships = []
shots = []
bursts = []
stars = []
for i in range(110):
    d = norm([random.random() - 0.5, random.random() - 0.5, random.random() - 0.5])
    stars.append(d)

state = "title"     # title, brief, fly, over, done, end, pause
mission = 0
unlocked = load("unlocked", 0)
best = load("best", 0)
score = 0
timer = 0
message = ""
message_timer = 0
lock = None
lock_time = 0
freighter = None
wave = 0

MISSIONS = 5


def say(key):
    global message, message_timer
    message = tr(key)
    message_timer = 160


def new_ship(kind, pos, f):
    s = obj()
    s.kind = kind
    s.pos = pos
    s.f = norm(f)
    s.u = [0, 1, 0]
    s.speed = 0.0
    s.cool = 60 + randint(0, 60)
    s.alive = True
    s.parent = None
    s.target = None
    s.flash = 0
    s.jink = 0
    s.side = 1
    s.extend = 0
    if kind == "fighter":
        s.hp = 5
        s.speed = 0.46
        s.radius = 2.0
    elif kind == "bomber":
        s.hp = 9
        s.speed = 0.3
        s.radius = 2.6
    elif kind == "drone":
        s.hp = 1
        s.speed = 0.06
        s.radius = 1.4
    elif kind == "freighter":
        s.hp = 40
        s.speed = 0.18
        s.radius = 5.0
    elif kind == "rock":
        s.hp = 8
        s.speed = 0.02 + random.random() * 0.03
        s.radius = 3.0
        s.size = 2 + random.random() * 2
        s.mesh = ROCKS[randint(0, 2)]
        s.spin = random.random() * 6
    elif kind == "carrier":
        s.hp = 9999
        s.speed = 0.05
        s.radius = 0
    elif kind == "turret":
        s.hp = 6
        s.radius = 2.2
    elif kind == "generator":
        s.hp = 10
        s.radius = 2.5
    elif kind == "core":
        s.hp = 16
        s.radius = 3.0
    ships.append(s)
    return s


def around(dist, spread):
    # a point ahead of the player, a little to the side
    p = add(me.pos, mul(me.f, dist))
    return add(p, [random.random() * spread - spread / 2, random.random() * spread / 3 - spread / 6, random.random() * spread - spread / 2])


def spawn_wave(n, kind):
    for i in range(n):
        p = around(120 + i * 8, 90)
        new_ship(kind, p, sub(me.pos, p))


def start_mission(n):
    global mission, state, timer, ships, shots, bursts, lock, freighter, wave, score
    mission = n
    ships = []
    shots = []
    bursts = []
    lock = None
    freighter = None
    wave = 0
    score = 0
    me.pos = [0, 0, 0]
    me.f = [0, 0, 1]
    me.u = [0, 1, 0]
    me.r = [1, 0, 0]
    me.speed = 0.45
    me.shield = 100
    me.hull = 100
    me.missiles = 6
    me.cool = 0
    me.mcool = 0
    me.hurt = 0
    me.roll = 0.0
    if n == 0:
        for i in range(6):
            p = around(40 + i * 12, 50)
            new_ship("drone", p, [0, 0, 1])
    if n == 1:
        spawn_wave(3, "fighter")
    if n == 2:
        freighter = new_ship("freighter", [12, -4, 30], [0, 0, 1])
        for i in range(4):
            b = new_ship("bomber", [randint(-60, 60), randint(-20, 20), 220 + i * 20], [0, 0, -1])
            b.target = freighter
    if n == 3:
        for i in range(22):
            r = new_ship("rock", [randint(-90, 90), randint(-40, 40), randint(30, 260)], [random.random() - 0.5, 0, random.random() - 0.5])
        spawn_wave(5, "fighter")
    if n == 4:
        c = new_ship("carrier", [0, -6, 160], [0, 0, -1])
        offsets = [[-5, 4, -10], [5, 4, -10], [-5, 4, 10], [5, 4, 10]]
        for o in offsets:
            t = new_ship("turret", add(c.pos, o), [0, 0, -1])
            t.parent = c
            t.offset = o
        for o in [[-7, 0, 0], [7, 0, 0]]:
            g = new_ship("generator", add(c.pos, o), [0, 0, 1])
            g.parent = c
            g.offset = o
        core = new_ship("core", add(c.pos, [0, 5, 14]), [0, 0, 1])
        core.parent = c
        core.offset = [0, 5, 14]
        spawn_wave(4, "fighter")
    state = "brief"
    timer = 0


def boom(pos, size):
    b = obj()
    b.pos = pos
    b.t = 0
    b.size = size
    b.dirs = []
    for i in range(10):
        b.dirs.append(norm([random.random() - 0.5, random.random() - 0.5, random.random() - 0.5]))
    bursts.append(b)
    sfx(70 + randint(0, 40), 0.4, "noise")


def fire(pos, f, owner, kind):
    s = obj()
    s.pos = pos
    s.vel = mul(f, 3.2 if kind == "laser" else 0.9)
    s.owner = owner
    s.kind = kind
    s.life = 70 if kind == "laser" else 260
    s.target = None
    shots.append(s)
    return s


def hurt(s, amount):
    global score
    if not s.alive:
        return
    if s.kind == "core" or s.kind == "generator":
        for g in ships:
            if g.kind == "generator" and g.alive and s.kind == "core":
                say("shield_up")
                return
    s.hp -= amount
    s.flash = 6
    if s.hp > 0:
        return
    s.alive = False
    score += 100 if s.kind == "bomber" or s.kind == "turret" else 50
    boom(s.pos, 3 if s.kind == "core" else 1.5)
    if s.kind == "generator":
        say("gen_down")
    if s.kind == "core":
        say("core_down")


def hit_me(amount):
    me.hurt = 10
    sfx(140, 0.15, "square")
    if me.shield > 0:
        me.shield -= amount
        if me.shield < 0:
            me.hull += me.shield
            me.shield = 0
    else:
        me.hull -= amount


def enemies_left():
    n = 0
    for s in ships:
        if s.alive and s.kind != "freighter" and s.kind != "rock" and s.kind != "carrier":
            n += 1
    return n


# ---------------- flying ----------------
def steer():
    pitch = 0.0
    yaw = 0.0
    if btn(UP):
        pitch = 0.03
    if btn(DOWN):
        pitch = -0.03
    if btn(LEFT):
        yaw = -0.03
    if btn(RIGHT):
        yaw = 0.03
    # nose up/down turns forward toward up; left/right turns forward toward right and banks the wings
    f = norm(add(mul(me.f, math.cos(pitch)), mul(me.u, math.sin(pitch))))
    u = norm(sub(me.u, mul(me.f, math.sin(pitch))))
    f = norm(add(f, mul(me.r, yaw)))
    me.roll = me.roll + (yaw * 8 - me.roll) * 0.1
    u = norm(sub(u, mul(f, dot(u, f))))
    me.f = f
    me.u = u
    me.r = cross(u, f)
    if btn(C):
        me.speed = max(0.15, me.speed - 0.01)
    if btn(D):
        me.speed = min(0.9, me.speed + 0.01)
    me.pos = add(me.pos, mul(me.f, me.speed))


def find_lock():
    global lock, lock_time
    best_s = None
    best_a = 0.96
    for s in ships:
        if s.alive and s.hp < 999 and s.kind != "rock" and s.kind != "freighter":
            d = sub(s.pos, me.pos)
            dist = length(d)
            if dist < 180:
                a = dot(norm(d), me.f)
                if a > best_a:
                    best_a = a
                    best_s = s
    if best_s is None:
        lock_time = 0
        lock = None
    elif best_s is lock:
        lock_time += 1
    else:
        lock = best_s
        lock_time = 0


def weapons():
    me.cool = max(0, me.cool - 1)
    me.mcool = max(0, me.mcool - 1)
    if btn(A) and me.cool == 0:
        side = 1 if timer % 2 == 0 else -1
        fire(add(add(me.pos, mul(me.r, side * 0.8)), mul(me.u, -0.5)), me.f, "me", "laser")
        me.cool = 7
        sfx(900, 0.05, "saw")
    if btnp(B) and me.mcool == 0 and me.missiles > 0:
        m = fire(add(me.pos, mul(me.u, -1)), me.f, "me", "missile")
        if lock is not None and lock_time > 40:
            m.target = lock
        me.missiles -= 1
        me.mcool = 30
        sfx(300, 0.3, "noise")


def think(s):
    if s.parent is not None:
        s.pos = add(s.parent.pos, s.offset)
    if s.kind == "rock":
        s.pos = add(s.pos, mul(s.f, s.speed))
        s.spin += 0.01
        return
    if s.kind == "carrier":
        s.pos = add(s.pos, mul(s.f, s.speed))
        return
    if s.kind == "generator" or s.kind == "core":
        return
    goal = me.pos
    if s.target is not None and s.target.alive:
        goal = s.target.pos
    else:
        # aim where you will be when the laser arrives
        goal = add(me.pos, mul(me.f, me.speed * length(sub(me.pos, s.pos)) / 3.2))
    d = sub(goal, s.pos)
    dist = length(d)
    if s.kind == "fighter" or s.kind == "bomber":
        want = norm(d)
        # attack runs: close in, fly past, keep going for a while, then turn back for the next pass
        if dist < 16 and s.extend == 0:
            s.extend = 100
        if s.extend > 0:
            s.extend -= 1
            want = s.f if s.extend > 40 else norm(add(s.f, [0, 0.3, 0]))
        # in your sights? fighters jink to the side for a moment
        if s.kind == "fighter" and s.jink == 0 and dist < 70 and dot(norm(sub(s.pos, me.pos)), me.f) > 0.985:
            s.jink = 30
            s.side = 1 if random.random() < 0.5 else -1
        if s.jink > 0:
            s.jink -= 1
            want = norm(add(want, mul(cross([0, 1, 0], s.f), s.side * 1.5)))
            if s.jink == 0:
                s.jink = -150               # it needs a while before it can jink again
        elif s.jink < 0:
            s.jink += 1
        s.f = turn(s.f, want, 0.05 if s.kind == "fighter" else 0.025)
        s.pos = add(s.pos, mul(s.f, s.speed))
    if s.kind == "drone":
        s.pos = add(s.pos, mul([math.sin(timer * 0.02 + s.radius), 0, 0], 0.05))
        return
    if s.kind == "freighter":
        s.pos = add(s.pos, mul(s.f, s.speed))
        return
    s.cool -= 1
    aim = dot(norm(d), s.f)
    if s.kind == "turret":
        aim = 1
    if s.cool <= 0 and dist < 90 and aim > 0.92:
        fire(add(s.pos, mul(norm(d), s.radius + 0.5)), norm(add(norm(d), [random.random() * 0.04 - 0.02, random.random() * 0.04 - 0.02, 0])), s, "laser")
        s.cool = 40 + randint(0, 40) if s.kind != "bomber" else 60
        sfx(500, 0.05, "square")


def near_segment(p, a, v, r):
    # is point p within r of the segment from a to a + v?
    t = max(0, min(1, dot(sub(p, a), v) / max(0.0001, dot(v, v))))
    return length(sub(p, add(a, mul(v, t)))) < r


def update_shots():
    for s in shots:
        if s.life <= 0:
            continue
        s.life -= 1
        if s.kind == "missile" and s.target is not None and s.target.alive:
            s.vel = mul(turn(norm(s.vel), norm(sub(s.target.pos, s.pos)), 0.12), 1.1)
        if s.owner == "me":
            for t in ships:
                if t.alive and t.radius > 0 and near_segment(t.pos, s.pos, s.vel, t.radius):
                    hurt(t, 1 if s.kind == "laser" else 6)
                    s.life = 0
                    break
        else:
            if near_segment(me.pos, s.pos, s.vel, 1.6):
                hit_me(5)
                s.life = 0
            elif freighter is not None and freighter.alive and near_segment(freighter.pos, s.pos, s.vel, freighter.radius):
                hurt(freighter, 1)
                s.life = 0
        s.pos = add(s.pos, s.vel)
    i = 0
    while i < len(shots):
        if shots[i].life <= 0:
            shots.pop(i)
        else:
            i += 1


def crashes():
    for s in ships:
        if s.alive and s.radius > 0 and s.kind != "core":
            if length(sub(s.pos, me.pos)) < s.radius + 1.2:
                hit_me(20 if s.kind == "rock" else 10)
                if s.kind != "freighter":
                    hurt(s, 99)


def check_goals():
    global state, timer, wave, unlocked, best
    if me.hull <= 0:
        state = "over"
        timer = 0
        say("lost")
        return
    if freighter is not None and not freighter.alive:
        state = "over"
        timer = 0
        say("freighter_lost")
        return
    if (mission == 1 or mission == 3) and enemies_left() == 0 and wave < 2:
        wave += 1
        say("wave")
        spawn_wave(3 + wave, "fighter")
        return
    if mission == 4 and enemies_left() > 0 and timer % 900 == 0 and wave < 3:
        wave += 1
        say("wave")
        spawn_wave(2, "fighter")
        return
    if mission == 2 and freighter is not None and enemies_left() == 0 and wave < 1:
        wave += 1
        for i in range(3):
            b = new_ship("bomber", add(freighter.pos, [randint(-80, 80), randint(-20, 20), 160]), [0, 0, -1])
            b.target = freighter
        say("wave")
        return
    if enemies_left() == 0:
        state = "done"
        timer = 0
        if mission + 1 > unlocked and mission + 1 < MISSIONS:
            unlocked = mission + 1
            save("unlocked", unlocked)
        total = score + me.hull + me.shield
        if total > best:
            best = total
            save("best", best)


def update():
    global state, timer, mission, message_timer
    timer += 1
    if message_timer > 0:
        message_timer -= 1
    if state == "title":
        if btnp(LEFT):
            mission = max(0, mission - 1)
        if btnp(RIGHT):
            mission = min(unlocked, mission + 1)
        if btnp(A) or btnp(START):
            start_mission(mission)
        return
    if state == "brief":
        if timer > 20 and (btnp(A) or btnp(START)):
            state = "fly"
            timer = 0
        return
    if state == "over":
        if timer > 40 and (btnp(A) or btnp(START)):
            start_mission(mission)
        return
    if state == "done":
        if timer > 40 and (btnp(A) or btnp(START)):
            if mission + 1 < MISSIONS:
                start_mission(mission + 1)
            else:
                state = "end"
                timer = 0
        return
    if state == "end":
        if timer > 60 and (btnp(A) or btnp(START)):
            state = "title"
            mission = 0
        return
    if btnp(START):
        state = "pause" if state == "fly" else "fly"
        return
    if state == "pause":
        return
    steer()
    weapons()
    find_lock()
    for s in ships:
        if s.alive:
            think(s)
        s.flash = max(0, s.flash - 1)
    update_shots()
    crashes()
    for b in bursts:
        b.t += 1
    while len(bursts) > 0 and bursts[0].t > 40:
        bursts.pop(0)
    if me.hurt > 0:
        me.hurt -= 1
    if me.shield < 100 and timer % 8 == 0:
        me.shield += 1
    check_goals()


# ---------------- drawing ----------------
def mesh_of(s):
    if s.kind == "fighter":
        return FIGHTER
    if s.kind == "bomber":
        return BOMBER
    if s.kind == "drone":
        return DRONE
    if s.kind == "freighter":
        return FREIGHTER
    if s.kind == "rock":
        return s.mesh
    if s.kind == "turret":
        return TURRET
    if s.kind == "generator":
        return GENERATOR
    if s.kind == "core":
        return GENERATOR
    return HULL


def draw_space(view_h):
    cls(0)
    view3d(0, 0, SCREEN_W, view_h)
    a = angles(me.f, me.u, me.r)
    v3_cam(me.pos[0], me.pos[1], me.pos[2], a[0], a[1], a[2] + me.roll)
    for d in stars:
        p = add(me.pos, mul(d, 300))
        v3_point(p[0], p[1], p[2], 7 if d[0] > 0 else 6)
    for s in ships:
        if not s.alive:
            continue
        sa = angles(s.f, [0, 1, 0], cross([0, 1, 0], s.f))
        if s.kind == "rock":
            v3_draw(s.mesh, s.pos[0], s.pos[1], s.pos[2], s.spin, s.spin * 0.7, 0, s.size)
        elif s.kind == "carrier":
            v3_draw(HULL, s.pos[0], s.pos[1], s.pos[2], sa[0], 0, 0, 1)
            v3_draw(TOWER, s.pos[0], s.pos[1] + 4, s.pos[2] + 8, sa[0], 0, 0, 1)
        elif s.kind == "core":
            v3_draw(GENERATOR, s.pos[0], s.pos[1], s.pos[2], timer * 0.05, 0, 0, 1.6)
        else:
            v3_draw(mesh_of(s), s.pos[0], s.pos[1], s.pos[2], sa[0], sa[1], 0, 1)
    for s in shots:
        e = sub(s.pos, mul(s.vel, 1.2))
        if s.kind == "missile":
            v3_line(s.pos[0], s.pos[1], s.pos[2], e[0], e[1], e[2], 7)
        else:
            v3_line(s.pos[0], s.pos[1], s.pos[2], e[0], e[1], e[2], 11 if s.owner == "me" else 8)
    for b in bursts:
        k = b.t * 0.15 * b.size
        for d in b.dirs:
            p = add(b.pos, mul(d, k))
            q = add(b.pos, mul(d, k * 0.6))
            v3_line(p[0], p[1], p[2], q[0], q[1], q[2], 10 if b.t < 12 else 9 if b.t < 25 else 5)
    v3_render()


def bar(x, y, value, color, label):
    text(label, x, y, 6)
    rect(x + 54, y, 52, 7, 5)
    rectfill(x + 55, y + 1, max(0, min(50, value // 2)), 5, color)


def draw_hud(view_h):
    cx = SCREEN_W // 2
    cy = view_h // 2
    line(cx - 6, cy, cx - 2, cy, 11)
    line(cx + 2, cy, cx + 6, cy, 11)
    line(cx, cy - 6, cx, cy - 2, 11)
    line(cx, cy + 2, cx, cy + 6, 11)
    # the locked target gets a box; red once a missile would follow it
    if lock is not None and lock.alive:
        sx = v3_sx(lock.pos[0], lock.pos[1], lock.pos[2])
        sy = v3_sy(lock.pos[0], lock.pos[1], lock.pos[2])
        if sx >= 0:
            rect(sx - 8, sy - 8, 16, 16, 8 if lock_time > 40 else 10)
    # radar: enemies seen from above, red above you and orange below
    rx = SCREEN_W - 40
    ry = view_h - 36
    circ(rx, ry, 30, 3)
    pset(rx, ry, 11)
    for s in ships:
        if s.alive and s.radius > 0:
            d = sub(s.pos, me.pos)
            x = dot(d, me.r) * 0.15
            y = dot(d, me.f) * 0.15
            if x * x + y * y < 840:
                c = 12 if s.kind == "freighter" else 6 if s.kind == "rock" else 8 if dot(d, me.u) > 0 else 9
                rectfill(rx + int(x) - 1, ry - int(y) - 1, 2, 2, c)
    rectfill(0, view_h, SCREEN_W, SCREEN_H - view_h, 17)
    bar(4, view_h + 4, me.shield, 12, tr("shield"))
    bar(4, view_h + 14, me.hull, 8 if me.hull < 30 else 11, tr("hull"))
    text(tr("missiles") + " " + str(me.missiles), 116, view_h + 4, 7)
    text(tr("speed") + " " + str(int(me.speed * 100)), 116, view_h + 14, 7)
    text(tr("enemies") + " " + str(enemies_left()), 222, view_h + 4, 10)
    text(tr("score") + " " + str(score), 222, view_h + 14, 10)
    if freighter is not None:
        bar(4, 4, freighter.hp * 5 // 2, 28, tr("convoy"))
    if message_timer > 0:
        text(message, cx - len(message) * 4, 18, 10)
    if me.hurt > 0:
        rect(0, 0, SCREEN_W, view_h, 8)
        rect(1, 1, SCREEN_W - 2, view_h - 2, 8)


def panel(y, h):
    rectfill(16, y, SCREEN_W - 32, h, 0)
    rect(16, y, SCREEN_W - 32, h, 12)


def draw():
    view_h = 156
    if state == "title" or state == "end":
        me.f = norm([math.sin(timer * 0.004), 0.1, math.cos(timer * 0.004)])
        me.u = [0, 1, 0]
        me.r = cross(me.u, me.f)
        me.pos = [0, 0, 0]
        me.roll = 0
        draw_space(SCREEN_H)
        panel(36, 96)
        text(tr("title"), 112, 46, 12)
        text(tr("tagline"), 26, 62, 6)
        if state == "end":
            text(tr("end1"), 26, 80, 10)
            text(tr("end2"), 26, 92, 7)
        else:
            text(tr("pick") + " " + str(mission + 1) + ": " + tr("m" + str(mission)), 26, 80, 10)
            text(tr("keys1"), 26, 96, 7)
            text(tr("keys2"), 26, 106, 7)
            if best > 0:
                text(tr("best") + " " + str(best), 26, 118, 13)
        return
    draw_space(view_h)
    draw_hud(view_h)
    if state == "brief":
        panel(40, 64)
        text(str(mission + 1) + ": " + tr("m" + str(mission)), 26, 48, 12)
        text(tr("b" + str(mission)), 26, 64, 7)
        text(tr("b" + str(mission) + "x"), 26, 76, 7)
        if (timer // 30) % 2 == 0:
            text(tr("press"), 26, 92, 10)
    if state == "over":
        panel(56, 40)
        text(message, 26, 64, 8)
        text(tr("retry"), 26, 80, 10)
    if state == "done":
        panel(56, 40)
        text(tr("won"), 26, 64, 11)
        text(tr("score") + " " + str(score + me.hull + me.shield), 26, 80, 10)
    if state == "pause":
        panel(66, 20)
        text(tr("paused"), 134, 72, 10)
