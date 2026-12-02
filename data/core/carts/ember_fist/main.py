# Ember Fist - a one-on-one fighting game for the KITE-32, written in KITE Python.
# Pick one of four fighters and climb the arcade ladder: the three others, then Volkar,
# the Ember Lord. Each match is best of three rounds.
#
# Left/Right: walk (hold back to block, back and Down blocks low).  Up: jump.  Down: crouch.
# A: light attack.  B: heavy attack.  Specials: a direction sequence plus a button.
# C after Down, Forward when the super meter is full: Ember Rush.  START: pause.
import math
import random

FLOOR = 166
WALL_L = 28
WALL_R = 292
ROUND_TIME = 60
GRAV = 0.32

# name, speed, light reach, heavy reach, light power, heavy power, health, special, drawn size
FIGHTERS = [["Rook", 1.1, 30, 40, 6, 14, 115, "quake", 64],
            ["Lyra", 1.9, 26, 36, 4, 9, 90, "dash", 64],
            ["Mako", 1.5, 28, 38, 5, 11, 100, "fireball", 64],
            ["Vela", 1.3, 40, 52, 5, 10, 100, "rise", 64],
            ["Volkar", 1.5, 34, 44, 7, 14, 150, "fireball", 74]]
SEQ = {"quake": [2, 5, 2], "dash": [4, 6], "fireball": [2, 6], "rise": [6, 2, 3], "super": [2, 6]}
SEQ_BTN = {"quake": "b", "dash": "a", "fireball": "a", "rise": "b"}
STAGES = ["stage0", "stage1", "stage2", "stage3"]


def mv(startup, active, recovery, power, hit, stun, bstun, push, down, pose, y0, y1, reach):
    m = obj()
    m.startup = startup
    m.active = active
    m.recovery = recovery
    m.power = power          # "l" / "h" for the fighter's own power, or a number
    m.hit = hit              # "high", "low" (block it crouching) or "air" (block it standing)
    m.stun = stun
    m.bstun = bstun
    m.push = push
    m.down = down            # knocks down
    m.pose = pose
    m.y0 = y0                # hitbox rows above the feet (scaled by the fighter's size)
    m.y1 = y1
    m.reach = reach          # "l" / "h" for the fighter's own reach, or a number
    return m


MOVES = {}
MOVES["light"] = mv(4, 3, 8, "l", "high", 15, 9, 2.0, False, 5, -54, -34, "l")
MOVES["heavy"] = mv(9, 4, 16, "h", "high", 21, 13, 3.4, False, 6, -50, -24, "h")
MOVES["low"] = mv(5, 3, 9, "l", "low", 14, 8, 2.0, False, 11, -14, 0, "l")
MOVES["sweep"] = mv(10, 4, 20, "h", "low", 0, 12, 2.5, True, 11, -12, 0, "h")
MOVES["jump_l"] = mv(3, 14, 0, "l", "air", 15, 9, 1.5, False, 5, -46, -20, "l")
MOVES["jump_h"] = mv(6, 12, 0, "h", "air", 19, 12, 2.5, False, 6, -40, -8, "h")
MOVES["fireball"] = mv(12, 1, 24, 10, "high", 18, 14, 3.0, False, 7, -46, -30, 0)
MOVES["dash"] = mv(6, 16, 14, 12, "high", 0, 14, 4.0, True, 6, -48, -22, 30)
MOVES["quake"] = mv(14, 6, 22, 14, "low", 0, 14, 3.0, True, 7, -14, 0, 84)
MOVES["rise"] = mv(3, 14, 24, 13, "high", 0, 14, 3.0, True, 6, -86, -16, 36)
MOVES["super"] = mv(8, 24, 18, 6, "high", 0, 16, 2.0, True, 7, -54, -12, 30)

# CPU: frames to react, chance to block, chance to attack, combos, by level (the ladder rung)
AI_REACT = [18, 12, 8, 5]
AI_BLOCK = [0.3, 0.45, 0.6, 0.7]
AI_AGGRO = [0.45, 0.55, 0.65, 0.75]

state = "title"
phase = "intro"
tick = 0
timer = 0
pick = 2
ladder = []
rung = 0
p1 = None
p2 = None
round_no = 1
clock = ROUND_TIME * 60
stop = 0
slow = 0
shake = 0
flash = 0
banner = ""
banner_t = 0
score = 0
continues = 0
projs = []
parts = []
stars = []
best = load("best", 0)
clears = load("clears", 0)
cleared = load("cleared", [])
for i in range(40):
    stars.append([random.randint(0, 319), random.randint(0, 90)])


def new_input():
    i = obj()
    i.l = False
    i.r = False
    i.u = False
    i.d = False
    i.pa = False
    i.pb = False
    i.pc = False
    return i


def new_fighter(idx, x, cpu, level):
    f = obj()
    d = FIGHTERS[idx]
    f.idx = idx
    f.name = d[0]
    f.speed = d[1]
    f.rl = d[2]
    f.rh = d[3]
    f.pl = d[4]
    f.ph = d[5]
    f.maxhp = d[6]
    f.special = d[7]
    f.size = d[8]
    f.hp = f.maxhp
    f.x = x
    f.y = 0
    f.vx = 0
    f.vy = 0
    f.face = 1 if x < 160 else -1
    f.st = "idle"
    f.t = 0
    f.move = ""
    f.mt = 0
    f.hit_done = False
    f.meter = 0
    f.combo = 0
    f.best_combo = 0
    f.hist = []
    f.lastdir = 5
    f.inv = 0
    f.knock = False
    f.wins = 0
    f.rush = 0
    f.rush_t = 0
    f.cpu = cpu
    f.level = level
    f.inp = new_input()
    f.wait = 0
    f.want = ""
    f.combo_plan = False
    f.dealt = 0
    return f


def reset_fighter(f, x):
    f.hp = f.maxhp
    f.x = x
    f.y = 0
    f.vx = 0
    f.vy = 0
    f.st = "idle"
    f.move = ""
    f.inv = 0
    f.rush = 0
    f.knock = False
    f.hist = []
    f.combo = 0


# ---------------- effects ----------------
def burst(x, y, n, kind, power):
    for k in range(n):
        p = obj()
        p.x = x
        p.y = y
        a = random.random() * 6.28
        s = power * (0.4 + random.random())
        p.vx = math.cos(a) * s
        p.vy = math.sin(a) * s - 1
        p.life = random.randint(10, 24)
        p.kind = kind
        parts.append(p)
    while len(parts) > 80:
        parts.pop(0)


def say(key, frames):
    global banner, banner_t
    banner = tr(key)
    banner_t = frames


# ---------------- input ----------------
def read_pad(f):
    i = f.inp
    i.l = btn(LEFT)
    i.r = btn(RIGHT)
    i.u = btn(UP)
    i.d = btn(DOWN)
    i.pa = btnp(A)
    i.pb = btnp(B)
    i.pc = btnp(C)


def fwd(f):
    return f.inp.r if f.face > 0 else f.inp.l


def back(f):
    return f.inp.l if f.face > 0 else f.inp.r


def numpad(f):
    i = f.inp
    d = 5
    if fwd(f):
        d = 6
    if back(f):
        d = 4
    if i.d:
        d = d - 3
    elif i.u:
        d = d + 3
    return d


# was this sequence of directions (in order, other directions may sit between) entered lately?
def seq_match(h, seq, window):
    i = len(seq) - 1
    j = len(h) - 1
    while j >= 0 and i >= 0:
        if h[j][1] < tick - window:
            return False
        if h[j][0] == seq[i]:
            i -= 1
        j -= 1
    return i < 0


def has_proj(f):
    for p in projs:
        if p.owner == f:
            return True
    return False


def wanted_special(f):
    i = f.inp
    if f.cpu:
        w = f.want
        f.want = ""
        if w == "super" and f.meter < 100:
            return ""
        if w == "fireball" and has_proj(f):
            return ""
        return w
    if i.pc and f.meter >= 100 and seq_match(f.hist, SEQ["super"], 24):
        return "super"
    s = f.special
    pressed = i.pa if SEQ_BTN[s] == "a" else i.pb
    if pressed and seq_match(f.hist, SEQ[s], 20):
        if s == "fireball" and has_proj(f):
            return ""
        return s
    return ""


# ---------------- fighting ----------------
def start_move(f, name):
    global flash
    f.st = "attack"
    f.move = name
    f.mt = 0
    f.hit_done = False
    if name == "rise":
        f.inv = 10
    if name == "super":
        f.meter = 0
        flash = 12
        say("super", 50)
        sfx(220, 0.4, "saw")
    elif name == "fireball" or name == "dash" or name == "quake" or name == "rise":
        sfx(330, 0.12, "square")
    else:
        sfx(700 if name == "light" else 400, 0.04, "noise")


def power_of(f, m):
    if m.power == "l":
        return f.pl
    if m.power == "h":
        return f.ph
    return m.power


def reach_of(f, m):
    if m.reach == "l":
        return f.rl
    if m.reach == "h":
        return f.rh
    return m.reach


def grounded(f):
    return f.y >= 0 and f.vy >= 0


def crouching(f):
    if f.st == "crouch":
        return True
    if f.st == "block" and f.inp.d:
        return True
    return f.st == "attack" and (f.move == "low" or f.move == "sweep")


def hurtbox(f):
    if f.st == "down" or f.st == "ko" or f.inv > 0:
        return None
    k = f.size / 64
    top = -56 * k
    if crouching(f):
        top = -36 * k
    x0 = f.x - 11 * k
    x1 = f.x + 11 * k
    if f.st == "attack" and f.mt > MOVES[f.move].startup:
        if f.face > 0:
            x1 = x1 + 12
        else:
            x0 = x0 - 12
    if not grounded(f):
        return [x0, x1, f.y - 52 * k, f.y - 6 * k]
    return [x0, x1, f.y + top, f.y]


def can_block(o, m):
    if not grounded(o):
        return False
    if o.st != "idle" and o.st != "walk" and o.st != "crouch" and o.st != "block":
        return False
    if not back(o):
        return False
    if m.hit == "low":
        return o.inp.d
    if m.hit == "air":
        return not o.inp.d
    return True


def land_hit(f, o, m, hx, hy, dirx):
    global stop, shake, slow, phase, timer
    dmg = power_of(f, m)
    if can_block(o, m):
        o.st = "block"
        o.t = m.bstun
        o.vx = dirx * m.push
        if m.power != "l" and m.power != "h":
            o.hp -= max(1, dmg // 5)
        f.meter = min(100, f.meter + 3)
        o.meter = min(100, o.meter + 5)
        burst(hx, hy, 4, 2, 1.2)
        sfx(1400, 0.03, "square")
        stop = 4
        if o.hp <= 0:
            o.hp = 1
        return
    if o.st == "hit" or o.st == "down":
        f.combo += 1
    else:
        f.combo = 1
    f.best_combo = max(f.best_combo, f.combo)
    scaled = max(1, int(dmg * (1 - min(0.5, (f.combo - 1) * 0.1))))
    o.hp -= scaled
    f.dealt += scaled
    o.st = "hit"
    o.t = m.stun
    o.vx = dirx * m.push
    o.combo = 0
    if m.down or not grounded(o) or o.hp <= 0:
        o.knock = True
        o.vy = -3.6
        o.y = min(o.y, -1)
        o.vx = dirx * 2.4
    f.meter = min(100, f.meter + 8)
    o.meter = min(100, o.meter + 6)
    heavy = m.power != "l"
    burst(hx, hy, 6 if heavy else 3, 0, 2.2 if heavy else 1.4)
    if GORE and heavy:
        burst(hx, hy, 5, 1, 1.8)
    sfx(160 if heavy else 260, 0.08, "noise")
    stop = 8 if heavy else 5
    if heavy:
        shake = 8
    if o.hp <= 0:
        o.hp = 0
        o.st = "ko"
        o.knock = True
        o.vy = -4.5
        o.vx = dirx * 2.2
        slow = 90
        shake = 14
        phase = "ko"
        timer = 0
        say("ko", 150)
        sfx(90, 0.9, "saw")


def check_hit(f, o, m):
    hb = hurtbox(o)
    if hb is None:
        return
    if f.move == "quake" and not grounded(o):
        return
    k = f.size / 64
    reach = reach_of(f, m) * k
    a = f.x + f.face * 6
    b = f.x + f.face * reach
    x0 = min(a, b)
    x1 = max(a, b)
    y0 = f.y + m.y0 * k
    y1 = f.y + m.y1 * k
    if x1 < hb[0] or x0 > hb[1] or y1 < hb[2] or y0 > hb[3]:
        return
    f.hit_done = True
    hx = hb[0] if f.face > 0 else hb[1]
    hy = max(y0, hb[2]) + 6
    if f.move == "super" and not can_block(o, m):
        f.rush = 5
        f.rush_t = 0
        f.st = "rush"
        o.st = "hit"
        o.t = 40
        o.vx = 0
        return
    land_hit(f, o, m, hx, hy, f.face)


def step_move(f, o):
    global shake
    m = MOVES[f.move]
    f.mt += 1
    if f.mt == m.startup + 1:
        if f.move == "fireball":
            p = obj()
            p.owner = f
            p.x = f.x + f.face * 22
            p.y = -32 * f.size / 64
            p.vx = f.face * 3.2
            p.big = f.idx == 4
            projs.append(p)
        if f.move == "rise":
            f.vy = -6.2
            f.vx = f.face * 1.2
        if f.move == "quake":
            shake = 6
            for k in range(6):
                burst(f.x + f.face * (16 + k * 12), FLOOR - 4, 2, 3, 1.0)
    active = f.mt > m.startup and f.mt <= m.startup + m.active
    if f.move == "dash" and active:
        f.x += f.face * 5
    if f.move == "super" and active:
        f.x += f.face * 6.5
        if tick % 2 == 0:
            burst(f.x - f.face * 10, FLOOR - 30, 1, 0, 0.6)
    if active and not f.hit_done:
        check_hit(f, o, m)
        if f.st != "attack":
            return
    # cancels: a light that hits flows into a heavy or a special
    if f.hit_done and (f.move == "light" or f.move == "low") and f.mt > m.startup:
        s = wanted_special(f)
        if s != "":
            start_move(f, s)
            return
        if f.inp.pb:
            start_move(f, "heavy")
            return
    air = f.move == "jump_l" or f.move == "jump_h"
    if f.mt > m.startup + m.active + m.recovery and not air:
        f.st = "idle" if grounded(f) else "jump"
        f.move = ""


def step_rush(f, o):
    global shake, stop
    f.rush_t += 1
    o.t = 20
    if f.rush_t % 7 == 0:
        f.rush -= 1
        f.combo += 1
        f.best_combo = max(f.best_combo, f.combo)
        o.hp -= 6
        f.dealt += 6
        burst(o.x - f.face * 6, FLOOR - 36 - random.randint(0, 16), 5, 0, 2.4)
        if GORE:
            burst(o.x, FLOOR - 40, 3, 1, 1.6)
        sfx(200 + f.rush * 40, 0.06, "noise")
        shake = 6
        stop = 3
        if f.rush <= 0 or o.hp <= 0:
            o.hp = max(o.hp, 1)
            o.hp -= 6
            o.st = "hit"
            land_hit_finish(f, o)


def land_hit_finish(f, o):
    global slow, phase, timer, shake
    f.st = "idle"
    f.move = ""
    o.knock = True
    o.vy = -4
    o.y = -1
    o.vx = f.face * 3
    o.t = 0
    shake = 12
    if o.hp <= 0:
        o.hp = 0
        o.st = "ko"
        slow = 90
        phase = "ko"
        timer = 0
        say("ko", 150)
        sfx(90, 0.9, "saw")


def physics(f):
    if not grounded(f) or f.y < 0:
        f.vy += GRAV
        f.y += f.vy
        f.x += f.vx
        if f.y >= 0:
            f.y = 0
            f.vy = 0
            f.vx = 0
            burst(f.x, FLOOR - 2, 2, 3, 0.6)
            if f.st == "ko":
                f.st = "ko"
            elif f.knock:
                f.knock = False
                f.st = "down"
                f.t = 44
                sfx(70, 0.12, "noise")
            elif f.st == "attack" or f.st == "jump" or f.st == "hit":
                f.st = "idle"
                f.move = ""
    else:
        f.x += f.vx
        f.vx *= 0.8
    f.x = max(WALL_L, min(WALL_R, f.x))


def step_fighter(f, o):
    d = numpad(f)
    if d != f.lastdir:
        f.hist.append([d, tick])
        if len(f.hist) > 10:
            f.hist.pop(0)
        f.lastdir = d
    if f.inv > 0:
        f.inv -= 1
    if f.st == "ko" or f.st == "win":
        physics(f)
        return
    if f.st == "rush":
        step_rush(f, o)
        return
    if f.st == "hit" or f.st == "block":
        physics(f)
        if f.st == "hit" and f.knock:
            return
        f.t -= 1
        if f.t <= 0 and grounded(f):
            f.st = "idle"
        return
    if f.st == "down":
        f.t -= 1
        if f.t <= 0:
            f.st = "idle"
            f.inv = 18
        return
    if f.st == "attack":
        step_move(f, o)
        physics(f)
        return
    if f.st == "jump":
        if f.inp.pa or f.inp.pb:
            start_move(f, "jump_l" if f.inp.pa else "jump_h")
        physics(f)
        return
    # on the ground and free to act
    f.face = 1 if o.x > f.x else -1
    s = wanted_special(f)
    if s != "":
        start_move(f, s)
        return
    i = f.inp
    if i.pa or i.pb:
        if i.d:
            start_move(f, "low" if i.pa else "sweep")
        else:
            start_move(f, "light" if i.pa else "heavy")
        return
    if i.u:
        f.st = "jump"
        f.vy = -5.8
        f.vx = 0
        if fwd(f):
            f.vx = f.face * f.speed * 1.3
        if back(f):
            f.vx = -f.face * f.speed * 1.1
        f.y = -1
        sfx(500, 0.05, "triangle")
        return
    if i.d:
        f.st = "crouch"
        return
    f.st = "idle"
    if fwd(f):
        f.st = "walk"
        f.x += f.face * f.speed
    elif back(f):
        f.st = "walk"
        f.x -= f.face * f.speed * 0.75
    physics(f)


def separate(a, b):
    if abs(a.y - b.y) > 40:
        return
    gap = 24 * (a.size + b.size) / 128
    d = b.x - a.x
    if abs(d) < gap:
        push = (gap - abs(d)) / 2
        s = 1 if d >= 0 else -1
        if d == 0:
            s = a.face
        a.x = max(WALL_L, min(WALL_R, a.x - s * push))
        b.x = max(WALL_L, min(WALL_R, b.x + s * push))


def step_projectiles():
    global projs
    keep = []
    for p in projs:
        p.x += p.vx
        o = p2 if p.owner == p1 else p1
        alive = p.x > 0 and p.x < 320
        for q in projs:
            if q != p and q.owner != p.owner and abs(q.x - p.x) < 16:
                alive = False
                burst(p.x, FLOOR + p.y, 6, 0, 1.6)
        hb = hurtbox(o)
        if alive and hb is not None and p.x + 10 > hb[0] and p.x - 10 < hb[1] and FLOOR + p.y > FLOOR + hb[2] and p.y - 8 < hb[3]:
            land_hit(p.owner, o, MOVES["fireball"], p.x, FLOOR + p.y, 1 if p.vx > 0 else -1)
            alive = False
        if alive:
            keep.append(p)
    projs = keep


# ---------------- the CPU ----------------
def ai_think(f, o):
    i = f.inp
    i.pa = False
    i.pb = False
    i.pc = False
    lv = f.level
    if f.st == "attack" and f.hit_done and f.combo_plan and (f.move == "light" or f.move == "low"):
        f.combo_plan = False
        if f.special != "quake" and lv >= 3 and random.random() < 0.5:
            f.want = f.special
        else:
            i.pb = True
    if f.wait > 0:
        f.wait -= 1
        return
    react = AI_REACT[lv]
    f.wait = react + random.randint(0, react // 2)
    dist = abs(o.x - f.x)
    toward_right = o.x > f.x
    i.l = False
    i.r = False
    i.u = False
    i.d = False
    threat = o.st == "attack" and dist < reach_of(o, MOVES[o.move]) * o.size / 64 + 34
    for p in projs:
        if p.owner == o and abs(p.x - f.x) < 110:
            threat = True
    if threat and random.random() < AI_BLOCK[lv]:
        if toward_right:
            i.l = True
        else:
            i.r = True
        i.d = o.st == "attack" and MOVES[o.move].hit == "low"
        f.wait = react // 2 + 4
        return
    if not grounded(o) and dist < 80 and random.random() < AI_AGGRO[lv]:
        if f.special == "rise":
            f.want = "rise"
        else:
            i.pb = True
        return
    if dist > f.rh * f.size / 64 + 6:
        r = random.random()
        if f.special == "fireball" and r < 0.2 + lv * 0.05:
            f.want = "fireball"
        elif f.special == "dash" and dist < 130 and r < 0.25:
            f.want = "dash"
        elif r < 0.33:
            i.u = True
            if toward_right:
                i.r = True
            else:
                i.l = True
        else:
            if toward_right:
                i.r = True
            else:
                i.l = True
            f.wait = react // 2
        return
    if f.meter >= 100 and lv >= 1 and random.random() < 0.5:
        f.want = "super"
        return
    r = random.random()
    if r < AI_AGGRO[lv]:
        r2 = random.random()
        if r2 < 0.4:
            i.pa = True
        elif r2 < 0.65:
            i.pb = True
        elif r2 < 0.82:
            i.d = True
            i.pa = True
        elif f.special == "quake" and r2 < 0.92:
            f.want = "quake"
        else:
            i.d = True
            i.pb = True
        f.combo_plan = lv >= 2 and random.random() < 0.6
    elif r < AI_AGGRO[lv] + 0.15:
        if toward_right:
            i.l = True
        else:
            i.r = True
    else:
        if toward_right:
            i.l = True
        else:
            i.r = True
        i.d = random.random() < 0.4


# ---------------- matches and rounds ----------------
def start_ladder():
    global ladder, rung, score, continues
    ladder = []
    for k in range(4):
        if k != pick:
            ladder.append(k)
    ladder.append(4)
    rung = 0
    score = 0
    continues = 0
    start_match()


def start_match():
    global p1, p2, state, timer, round_no
    p1 = new_fighter(pick, 90, False, 0)
    p2 = new_fighter(ladder[rung], 230, True, rung)
    round_no = 1
    state = "vs"
    timer = 0


def start_round():
    global phase, timer, clock, projs, parts, slow, stop
    reset_fighter(p1, 90)
    reset_fighter(p2, 230)
    p1.face = 1
    p2.face = -1
    projs = []
    parts = []
    slow = 0
    stop = 0
    clock = ROUND_TIME * 60
    phase = "intro"
    timer = 0


def end_round(winner):
    global phase, timer, score
    if winner is not None:
        winner.wins += 1
    if winner == p1:
        score += p1.hp * 10 + clock // 60 * 20
        if p1.hp == p1.maxhp:
            score += 3000
            say("perfect", 120)
    phase = "over"
    timer = 0


def after_round():
    global state, timer, round_no, best, clears, cleared
    if p1.wins >= 2:
        state = "won"
        timer = 0
        sfx(880, 0.4, "triangle")
        if rung == len(ladder) - 1:
            state = "ending"
            clears += 1
            save("clears", clears)
            if pick not in cleared:
                cleared.append(pick)
                save("cleared", cleared)
            sfx(1046, 0.8, "triangle")
        if score > best:
            best = score
            save("best", best)
        return
    if p2.wins >= 2:
        state = "lost"
        timer = 0
        sfx(110, 0.8, "saw")
        return
    round_no += 1
    start_round()


def step_fight():
    global phase, timer, clock, stop, slow
    if phase == "intro":
        if timer == 1:
            say("round" + str(min(round_no, 3)), 60)
            sfx(440, 0.2, "square")
        if timer == 61:
            say("fight", 40)
            sfx(880, 0.3, "square")
        if timer > 70:
            phase = "fight"
        return
    if phase == "over":
        if timer > 100:
            after_round()
        return
    if stop > 0:
        stop -= 1
        return
    if slow > 0:
        slow -= 1
        if slow % 3 != 0:
            return
    if phase == "fight":
        read_pad(p1)
        ai_think(p2, p1)
        clock -= 1
    else:
        p1.inp = new_input()
        p2.inp = new_input()
    step_fighter(p1, p2)
    step_fighter(p2, p1)
    separate(p1, p2)
    step_projectiles()
    if phase == "fight" and clock <= 0:
        clock = 0
        say("time", 100)
        phase = "time"
        timer = 0
    if phase == "time" and timer > 90:
        ratio1 = p1.hp / p1.maxhp
        ratio2 = p2.hp / p2.maxhp
        if ratio1 > ratio2:
            end_round(p1)
        elif ratio2 > ratio1:
            end_round(p2)
        else:
            end_round(None)
    if phase == "ko" and slow == 0 and timer > 110 and grounded(p1) and grounded(p2):
        if p1.st == "ko":
            p2.st = "win"
            end_round(p2)
        else:
            p1.st = "win"
            end_round(p1)


def update():
    global tick, timer, state, pick, shake, flash, banner_t, parts, rung, continues
    tick += 1
    timer += 1
    if shake > 0:
        shake -= 1
    if flash > 0:
        flash -= 1
    if banner_t > 0:
        banner_t -= 1
    keep = []
    for p in parts:
        p.life -= 1
        p.x += p.vx
        p.y += p.vy
        p.vy += 0.2
        if p.life > 0:
            keep.append(p)
    parts = keep
    if state == "title":
        if timer > 20 and (btnp(A) or btnp(START)):
            state = "select"
            timer = 0
        return
    if state == "select":
        if btnp(LEFT):
            pick = (pick + 3) % 4
            sfx(600, 0.04, "square")
        if btnp(RIGHT):
            pick = (pick + 1) % 4
            sfx(600, 0.04, "square")
        if btnp(B):
            state = "title"
            timer = 0
        if timer > 10 and btnp(A):
            start_ladder()
        return
    if state == "vs":
        if timer > 40 and btnp(A):
            state = "fight"
            start_round()
        return
    if state == "fight":
        if btnp(START) and phase == "fight":
            state = "paused"
            return
        step_fight()
        return
    if state == "paused":
        if btnp(START):
            state = "fight"
        return
    if timer < 40:
        return
    if state == "won" and btnp(A):
        rung += 1
        start_match()
    elif state == "lost":
        if btnp(A):
            continues += 1
            start_match()
        elif btnp(B):
            state = "title"
            timer = 0
    elif state == "ending" and btnp(A):
        state = "title"
        timer = 0


# ---------------- drawing ----------------
def centered(s, y, c):
    w = text(s, 0, -20, 0)
    text(s, 160 - w // 2, y, c)


def panel(x, y, w, h):
    rectfill(x, y, w, h, 17)
    rect(x, y, w, h, 2)


def draw_stage(s, ox, oy):
    if s == 0:
        # a temple yard at dusk
        rectfill(0, 0, 320, 50, 18)
        rectfill(0, 50, 320, 40, 2)
        rectfill(0, 90, 320, 30, 24)
        circfill(240 + ox, 92, 22, 9)
        rectfill(0, 104 + oy, 320, 8, 21)
        for k in range(3):
            x = 30 + k * 110 + ox
            rectfill(x, 70 + oy, 50, 42, 52)
            rectfill(x - 8, 64 + oy, 66, 6, 16)
            rectfill(x + 18, 90 + oy, 14, 22, 16)
        rectfill(0, 112 + oy, 320, 70, 41)
        for k in range(8):
            line(0, 120 + k * 8 + oy, 320, 120 + k * 8 + oy, 40)
    elif s == 1:
        # the harbour at night
        rectfill(0, 0, 320, 100, 48)
        for st in stars:
            pset(st[0], st[1], 7 if (st[0] + tick // 30) % 5 else 6)
        circfill(60 + ox, 30, 10, 59)
        rectfill(0, 100 + oy, 320, 28, 49)
        for k in range(12):
            y = 104 + (k * 7) % 22 + oy
            x = (k * 53 + tick // 3) % 330 - 10 + ox
            line(x, y, x + 14, y, 50)
        for k in range(4):
            rectfill(200 + k * 26 + ox, 74 + oy - k * 6, 22, 26 + k * 6, 33)
        rectfill(0, 128 + oy, 320, 60, 55)
        for k in range(16):
            line(k * 20 + ox, 128 + oy, k * 20 + ox, 180, 40)
    elif s == 2:
        # a market street with lanterns
        rectfill(0, 0, 320, 120, 62)
        for k in range(6):
            x = k * 56 + ox
            rectfill(x, 30 + oy, 50, 90, 19 if k % 2 else 29)
            rectfill(x + 8, 50 + oy, 12, 14, 59 if (k + tick // 40) % 3 else 58)
            rectfill(x + 30, 50 + oy, 12, 14, 59)
        line(0, 40 + oy, 320, 46 + oy, 0)
        for k in range(8):
            x = k * 42 + 10 + ox
            y = 41 + oy + k % 2 * 2
            circfill(x, y + 6, 4, 8 if (k + tick // 25) % 4 else 9)
        rectfill(0, 120 + oy, 320, 60, 36)
        for k in range(10):
            rect(k * 34 - 6 + ox, 124 + oy, 30, 12, 35)
            rect(k * 34 + 10 + ox, 136 + oy, 30, 12, 35)
    else:
        # the ember crater
        rectfill(0, 0, 320, 60, 52)
        rectfill(0, 60, 320, 40, 53)
        rectfill(0, 100, 320, 20, 54)
        for x in range(320):
            h = max(0, 76 - abs(x - 170) * 0.9)
            if abs(x - 170) < 16:
                h = 62 + abs(x - 170) * 0.9
            h = max(h, 16 + 8 * math.sin(x * 0.05) + 5 * math.sin(x * 0.13))
            line(x + ox, int(118 - h) + oy, x + ox, 118 + oy, 21)
        rectfill(156 + ox, 42 + oy, 29, 3, 9 if (tick // 10) % 2 else 25)
        for k in range(3):
            line(160 + k * 10 + ox, 45 + oy, 150 + k * 18 + ox, 80 + k * 6 + oy, 25)
        rectfill(0, 118 + oy, 320, 62, 16)
        for k in range(20):
            x = (k * 37 + tick * (1 + k % 3)) % 320
            y = 180 - (tick * (1 + k % 2) + k * 41) % 180
            pset(x, y, 9 if k % 2 else 10)
        rectfill(0, 172 + oy, 320, 8, 25)


def pose_of(f, o):
    if f.st == "ko" or f.st == "down":
        return 10
    if f.st == "hit":
        return 10 if f.knock and f.vy > 0 and f.y > -20 else 9
    if f.st == "block":
        return 3 if f.inp.d else 8
    if f.st == "rush":
        return 5 if (f.rush_t // 4) % 2 else 6
    if f.st == "attack":
        m = MOVES[f.move]
        if f.mt <= m.startup // 2 and f.move != "jump_l" and f.move != "jump_h":
            return 3 if f.move == "low" or f.move == "sweep" else 0
        return m.pose
    if f.st == "jump":
        return 4
    if f.st == "crouch":
        return 3
    if f.st == "win":
        return 7 if (tick // 20) % 2 else 0
    if back(f) and (o.st == "attack" or len(projs) > 0):
        return 8
    if f.st == "walk":
        return 2 if (tick // 8) % 2 else 0
    return (tick // 24) % 2


def draw_fighter(f, o, ox, oy):
    k = pose_of(f, o)
    cell = f.idx * 48 + (k // 4) * 16 + (k % 4) * 2
    s = f.size
    x = int(f.x - s / 2) + ox
    y = int(FLOOR + f.y - s) + 2 + oy
    if f.st == "hit" and (tick // 2) % 2:
        x += 1
    rectfill(int(f.x) - 14 + ox, FLOOR + oy, 28, 3, 33)
    if f.st == "rush" or (f.st == "attack" and f.move == "super"):
        circ(int(f.x) + ox, y + s // 2, s // 2 - 4 + tick % 4, 9)
    sspr((cell % 8) * 16, (cell // 8) * 16, 32, 32, x, y, s, s, f.face < 0)


def bar(x, w, value, top, right, c):
    rectfill(x, top, w, 7, 52)
    v = int(w * max(0, value))
    if right:
        rectfill(x + w - v, top, v, 7, c)
    else:
        rectfill(x, top, v, 7, c)
    rect(x - 1, top - 1, w + 2, 9, 7)


def draw_hud():
    bar(10, 124, p1.hp / p1.maxhp, 6, True, 10 if p1.hp > p1.maxhp * 0.3 else 8)
    bar(186, 124, p2.hp / p2.maxhp, 6, False, 10 if p2.hp > p2.maxhp * 0.3 else 8)
    text(p1.name, 10, 16, 7)
    w = text(p2.name, 0, -20, 0)
    text(p2.name, 310 - w, 16, 7)
    for k in range(2):
        circfill(126 - k * 10, 20, 3, 25 if p1.wins > k else 33)
        circfill(194 + k * 10, 20, 3, 25 if p2.wins > k else 33)
    rectfill(146, 2, 28, 16, 17)
    secs = (clock + 59) // 60
    w = text(str(secs), 0, -20, 0)
    text(str(secs), 160 - w // 2, 6, 8 if secs <= 10 else 7)
    for f in [p1, p2]:
        x = 10 if f == p1 else 230
        rectfill(x, 170, 80, 4, 33)
        full = f.meter >= 100
        rectfill(x, 170, int(80 * f.meter / 100), 4, (9 if (tick // 6) % 2 else 10) if full else 12)
        if full:
            text(tr("super_ready"), x, 160, 9)
    for f in [p1, p2]:
        if f.combo >= 2 and (f.st == "attack" or f.st == "rush" or (p2 if f == p1 else p1).st == "hit"):
            x = 12 if f == p1 else 240
            x += text(str(f.combo), x, 40, 10)
            text(tr("hits"), x + 4, 40, 9)


def draw_parts(ox, oy):
    for p in parts:
        x = int(p.x) + ox
        y = int(p.y) + oy
        if p.kind == 0:
            if p.life > 14:
                sspr(32, 480, 16, 16, x - 8, y - 8, 16, 16)
            else:
                rectfill(x, y, 2, 2, 10 if p.life % 2 else 9)
        elif p.kind == 1:
            rectfill(x, y, 2, 2, 8 if p.life % 3 else 53)
        elif p.kind == 2:
            rectfill(x, y, 2, 2, 7)
        else:
            sspr(48, 480, 16, 16, x - 6, y - 8, 12, 12)


def draw_fight():
    ox = 0
    oy = 0
    if shake > 0:
        ox = random.randint(-2, 2)
        oy = random.randint(-2, 2)
    draw_stage(rung if rung < 4 else 3, ox, oy)
    a = p1
    b = p2
    if p1.st == "attack" or p1.st == "rush":
        a = p2
        b = p1
    draw_fighter(a, b, ox, oy)
    draw_fighter(b, a, ox, oy)
    for p in projs:
        sx = 16 if p.big else 0
        sspr(16 + sx * 3, 480, 16, 16, int(p.x) - 16 + ox, FLOOR + int(p.y) - 16 + oy, 32, 32, p.vx < 0)
    draw_parts(ox, oy)
    if flash > 0:
        rect(0, 0, 320, 180, 7)
        rect(1, 1, 318, 178, 9)
    draw_hud()
    if banner_t > 0:
        w = text(banner, 0, -20, 0)
        rectfill(150 - w // 2, 72, w + 20, 20, 17)
        text(banner, 160 - w // 2, 78, 25 if (tick // 4) % 2 else 10)


def draw_title():
    cls(16)
    for k in range(30):
        x = (k * 47 + tick * (1 + k % 3)) % 320
        y = 180 - (tick * (1 + k % 2) + k * 31) % 180
        pset(x, y, 9 if k % 2 else 25)
    rectfill(0, 168, 320, 12, 52)
    sspr(0, 192, 32, 32, 30, 106, 64, 64)
    sspr(0, 384, 32, 32, 220, 96, 74, 74, True)
    panel(30, 8, 260, 100)
    centered(tr("title"), 16, 9)
    centered(tr("tagline"), 30, 7)
    centered(tr("t_keys1"), 46, 6)
    centered(tr("t_keys2"), 56, 6)
    centered(tr("t_keys3"), 66, 6)
    x = 60 + text(tr("best"), 60, 84, 13)
    text(str(best), x + 6, 84, 10)
    x = 60 + text(tr("clears"), 60, 94, 13)
    text(str(clears), x + 6, 94, 10)
    if (tick // 20) % 2 == 0:
        centered(tr("press_start"), 136, 10)


def draw_select():
    cls(17)
    centered(tr("choose"), 8, 9)
    for k in range(4):
        x = 8 + k * 78
        rectfill(x, 22, 72, 92, 2 if k == pick else 18)
        if k == pick:
            rect(x, 22, 72, 92, 10)
        cell = k * 48
        sspr((cell % 8) * 16, (cell // 8) * 16, 32, 32, x + 4, 24, 64, 64)
        text(FIGHTERS[k][0], x + 6, 90, 7)
        if k in cleared:
            text("*", x + 60, 90, 10)
        stats = [FIGHTERS[k][1] / 1.9, FIGHTERS[k][3] / 52, FIGHTERS[k][5] / 14]
        for j in range(3):
            rectfill(x + 6, 101 + j * 4, int(60 * stats[j]), 2, [11, 12, 8][j])
    d = FIGHTERS[pick]
    text(tr("speed"), 10, 120, 11)
    text(tr("reach"), 90, 120, 12)
    text(tr("power"), 170, 120, 8)
    text(tr("about" + str(pick)), 10, 134, 7)
    text(tr("special" + str(pick)), 10, 146, 10)
    text(tr("super_how"), 10, 158, 9)
    text(tr("select_keys"), 10, 170, 5)


def draw():
    if state == "title":
        draw_title()
        return
    if state == "select":
        draw_select()
        return
    draw_fight()
    if state == "vs":
        panel(40, 50, 240, 76)
        centered(tr("stage" + str(min(rung, 3))), 58, 13)
        centered(p1.name + "  " + tr("vs") + "  " + p2.name, 76, 10)
        if rung == len(ladder) - 1:
            centered(tr("boss"), 92, 8)
        else:
            x = 96 + text(tr("fight_no"), 96, 92, 7)
            text(str(rung + 1) + "/4", x + 6, 92, 7)
        centered(tr("press"), 110, 6)
    if state == "paused":
        panel(110, 70, 100, 20)
        centered(tr("paused"), 76, 10)
    if state == "won":
        panel(50, 56, 220, 60)
        centered(tr("you_win"), 64, 10)
        x = 80 + text(tr("score"), 80, 80, 7)
        text(str(score), x + 6, 80, 10)
        centered(tr("press"), 100, 6)
    if state == "lost":
        panel(40, 56, 240, 60)
        centered(tr("you_lose"), 64, 8)
        centered(tr("continue"), 82, 7)
        centered(tr("quit"), 96, 7)
    if state == "ending":
        panel(20, 40, 280, 96)
        centered(tr("end1"), 50, 10)
        centered(tr("end2"), 64, 7)
        centered(tr("end3"), 76, 7)
        x = 80 + text(tr("score"), 80, 96, 7)
        text(str(score), x + 6, 96, 10)
        centered(tr("press"), 118, 6)
