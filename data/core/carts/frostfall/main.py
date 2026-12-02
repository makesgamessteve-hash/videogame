# Frostfall - a survival game for the KITE-32, written in KITE Python.
# Your plane came down in a frozen valley. Keep warm, fed and watered, craft tools and a camp,
# and survive ten days. Then a signal fire on the ridge brings the rescue helicopter.
#
# Arrows: walk.  A: use what is in front of you (chop, mine, fish, pick, search, fight).
# B: craft.  C: bag (eat, drink, build).  D: torch on/off.  START: map.
import math
import random

W = 64
H = 64
T = 16
WIN_DAY = 11          # the rescue searches from the morning of day 11 (ten days survived)
MIN_FRAMES = 10       # frames per game minute while awake
REST_SPEED = 3.0      # game minutes per frame while resting at night (by day: one)
BAG_MAX = 40          # how many of one thing the bag holds

# kinds of tile
SNOW = 0
TREE = 1
STUMP = 2
ROCK = 3
ICE = 4
HOLE = 5
BUSH = 6
BARE = 7
CLIFF = 8
RIDGE = 9
CFLOOR = 10
CWALL = 11
MUSH = 12
CRATE = 13
OPENED = 14
BODY = 15
NOSE = 16
TAIL = 17
WING = 18
FIRE = 19
SHELTER = 20
CABIN = 21
CHEST = 22
SIGNAL = 23
#           0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19 20 21 22 23
SOLID = [False, True, False, True, False, True, True, True, True, False, False, True, True, True, True, True,
         True, True, True, True, False, False, True, True]
TOP = [-1, 2, 4, 5, -1, 7, 8, 9, 10, -1, -1, 13, 14, 15, 16, 17, 18, 19, 20, 21, 24, 25, 26, 27]
GROUND = [0, 11, 12, 6]   # snow, ridge, cave floor, ice

ITEMS = ["wood", "stone", "berry", "meat", "cooked", "fish", "cfish", "fur", "water", "scrap", "cloth", "tin", "mush",
         "axe", "pick", "spear", "torch", "coat", "fire", "shelter", "cabin", "chest", "signal"]
ICON = [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 21, 24, 25, 26, 27]
# what eating gives: [food, water, health]
FOOD = {"berry": [8, 3, 0], "meat": [15, 0, -8], "cooked": [45, 0, 2], "fish": [12, 2, -6], "cfish": [35, 0, 2],
        "tin": [30, 5, 0], "mush": [12, 0, 0], "water": [0, 40, 0]}
PLACE = {"fire": FIRE, "shelter": SHELTER, "cabin": CABIN, "chest": CHEST, "signal": SIGNAL}
TOOLS = ["axe", "pick", "spear", "coat"]
RECIPES = [["axe", [["wood", 3], ["stone", 2]]],
           ["pick", [["wood", 3], ["stone", 3], ["scrap", 1]]],
           ["spear", [["wood", 3], ["stone", 1]]],
           ["torch", [["wood", 2], ["cloth", 1]]],
           ["fire", [["wood", 4], ["stone", 4]]],
           ["shelter", [["wood", 10]]],
           ["coat", [["fur", 4], ["cloth", 2]]],
           ["cabin", [["wood", 24], ["stone", 10]]],
           ["chest", [["wood", 6]]],
           ["signal", [["wood", 16], ["stone", 6], ["cloth", 2]]]]
CRATES = [[["cloth", 2], ["tin", 1]], [["scrap", 2], ["cloth", 1]], [["tin", 1], ["water", 2]],
          [["torch", 1], ["cloth", 2]], [["scrap", 1], ["tin", 1], ["cloth", 1]]]
FIRE_R = 52           # pixels of warmth around a lit fire; wolves stay out of it
FUEL_WOOD = 240       # game minutes one log burns
FUEL_MAX = 720
TORCH_MIN = 480
DIRS = [[0, 1], [0, -1], [-1, 0], [1, 0]]   # facing: down, up, left, right
WEATHER = ["clearing", "snowing", "blizzard"]


def idx(x, y):
    return y * W + x


def inside(x, y):
    return 0 <= x < W and 0 <= y < H


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def blank(v):
    out = []
    for i in range(W * H):
        out.append(v)
    return out


def solid_at(x, y):
    tx = int(x) // T
    ty = int(y) // T
    if x < 0 or y < 0 or not inside(tx, ty):
        return True
    return SOLID[tile[idx(tx, ty)]]


def free_box(x, y, r):
    return not (solid_at(x - r, y - r) or solid_at(x + r, y - r) or solid_at(x - r, y + r) or solid_at(x + r, y + r))


def hour():
    return mins / 60.0


def is_night():
    return mins >= 20 * 60 or mins < 5 * 60


def say(key, extra):
    global msg, msg_t
    msg = tr(key) + extra
    msg_t = 180


def item_name(name):
    return tr("i_" + name)


# ---------------- the world, made over several frames ----------------
def new_game():
    global state, gen, tile, gnd, seen
    for i in range(tick % 997):   # the KITE starts its dice the same way each time: stir by the wait on the title
        random.random()
    tile = blank(SNOW)
    gnd = blank(0)
    seen = blank(0)
    reset_player()
    plan_world()
    gen = 0
    state = "making"


def plan_world():
    global lake, forests, rocks, caves, crash_x, crash_y, ridge_x
    ridge_x = random.randint(20, 34)
    crash_x = random.randint(24, 38)
    crash_y = random.randint(24, 30)
    lake = [random.randint(18, 44), random.randint(44, 52), random.randint(7, 10), random.randint(4, 6)]
    forests = []
    for k in range(16):
        forests.append([random.randint(4, W - 5), random.randint(8, H - 5), random.randint(3, 7)])
    rocks = []
    for k in range(8):
        rocks.append([random.randint(4, W - 5), random.randint(8, H - 5), random.randint(1, 3)])
    caves = [[random.randint(3, 8), random.randint(14, 34), 1], [random.randint(47, 52), random.randint(14, 34), -1]]


def ground_rows(y0, y1):
    for y in range(y0, y1):
        for x in range(W):
            i = idx(x, y)
            t = SNOW
            g = 0
            edge = 6 + (x * 7 + 3) % 3 - 1
            if y < edge or x < 2 or x > W - 3 or y > H - 3:
                t = CLIFF
            if ridge_x <= x < ridge_x + 10 and 1 <= y <= 6:
                t = SNOW
                g = 1
            if t == SNOW and g == 0:
                dx = (x - lake[0]) / lake[2]
                dy = (y - lake[1]) / lake[3]
                if dx * dx + dy * dy < 1:
                    t = ICE
                    g = 3
            if t == SNOW and g == 0:
                for f in forests:
                    if (x - f[0]) ** 2 + (y - f[1]) ** 2 <= f[2] * f[2] and random.random() < 0.7:
                        t = TREE
                if t == SNOW and random.random() < 0.06:
                    t = TREE
                for r in rocks:
                    if (x - r[0]) ** 2 + (y - r[1]) ** 2 <= r[2] * r[2] and random.random() < 0.6:
                        t = ROCK
                if t == SNOW and random.random() < 0.012:
                    t = ROCK
                if t == SNOW and random.random() < 0.012:
                    t = BUSH
            tile[i] = t
            gnd[i] = g


def carve(x0, y0, x1, y1):
    # a trail of open snow, first across, then up or down (trees and rocks on it are cleared)
    x = x0
    y = y0
    while x != x1:
        open_tile(x, y)
        x += 1 if x1 > x else -1
    while y != y1:
        open_tile(x, y)
        y += 1 if y1 > y else -1
    open_tile(x, y)


def open_tile(x, y):
    i = idx(x, y)
    if tile[i] == TREE or tile[i] == ROCK or tile[i] == BUSH or tile[i] == CLIFF:
        tile[i] = SNOW


def make_cave(c):
    x0 = c[0]
    y0 = c[1]
    w = 9
    h = 7
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            i = idx(x, y)
            gnd[i] = 2
            if y == y0 or y == y0 + h - 1 or x == x0 or x == x0 + w - 1:
                tile[i] = CWALL
            else:
                tile[i] = CFLOOR
    # the mouth faces the middle of the valley
    mx = x0 + w - 1 if c[2] == 1 else x0
    my = y0 + h // 2
    tile[idx(mx, my)] = CFLOOR
    tile[idx(mx + c[2], my)] = SNOW
    for k in range(3):
        tile[idx(x0 + 2 + k * 2, y0 + 1)] = ROCK
        tile[idx(x0 + 2 + k * 2, y0 + h - 2)] = MUSH
    carve(mx + c[2], my, crash_x, crash_y + 3)


def make_crash():
    global px, py, holes
    for y in range(crash_y - 3, crash_y + 5):
        for x in range(crash_x - 5, crash_x + 6):
            tile[idx(x, y)] = SNOW
            gnd[idx(x, y)] = 0
    tile[idx(crash_x - 2, crash_y)] = NOSE
    tile[idx(crash_x - 1, crash_y)] = BODY
    tile[idx(crash_x, crash_y)] = BODY
    tile[idx(crash_x + 1, crash_y)] = TAIL
    tile[idx(crash_x - 1, crash_y - 1)] = WING
    tile[idx(crash_x, crash_y + 1)] = WING
    spots = [[-4, -2], [3, -2], [-3, 2], [3, 2], [5, 0]]
    for s in spots:
        tile[idx(crash_x + s[0], crash_y + s[1])] = CRATE
    carve(crash_x, crash_y + 3, ridge_x + 5, 6)
    carve(crash_x, crash_y + 3, lake[0], lake[1] - lake[3])
    holes = 0
    tries = 0
    while holes < 4 and tries < 400:
        tries += 1
        x = random.randint(lake[0] - lake[2] + 1, lake[0] + lake[2] - 1)
        y = random.randint(lake[1] - lake[3] + 1, lake[1] + lake[3] - 1)
        if tile[idx(x, y)] == ICE and tile[idx(x, y - 1)] == ICE:
            tile[idx(x, y)] = HOLE
            holes += 1
    px = crash_x * T + 8
    py = (crash_y + 2) * T + 8


def make_world():
    global gen, state
    if gen < 8:
        ground_rows(gen * 8, gen * 8 + 8)
    elif gen == 8:
        for c in caves:
            make_cave(c)
    elif gen == 9:
        make_crash()
        spawn_animals(14, 6)
        state = "play"
        say("welcome", "")
        save_game()
    gen += 1


# ---------------- the survivor ----------------
def reset_player():
    global px, py, face, walk, warm, food, water, stam, hp, inv, day, mins, weather, weather_left, torch_lit
    global torch_left, resting, fish_t, fish_i, hit_i, hit_n, swing_t, fires, chests, regrow, animals, signal_lit
    global hurt_t, cause, last_bite, sick, rescue_t, prev_night, opened, sig_i
    px = 0
    py = 0
    face = 0
    walk = 0
    warm = 100.0
    food = 80.0
    water = 80.0
    stam = 100.0
    hp = 100.0
    inv = {}
    for name in ITEMS:
        inv[name] = 0
    inv["water"] = 1
    inv["tin"] = 1
    day = 1
    mins = 8 * 60.0
    weather = 0
    weather_left = 240.0
    torch_lit = False
    torch_left = 0.0
    resting = False
    fish_t = 0
    fish_i = -1
    hit_i = -1
    hit_n = 0
    swing_t = 0
    fires = []        # [tile, fuel minutes]
    chests = []       # [tile, {item: count}]
    regrow = []       # [tile, kind, day]
    animals = []
    signal_lit = False
    hurt_t = 0
    cause = ""
    last_bite = 0
    sick = 0
    rescue_t = 0
    prev_night = False
    opened = 0
    sig_i = -1


def save_game():
    ch = []
    for c in chests:
        ch.append([c[0], c[1]])
    save("game", {"tile": tile, "gnd": gnd, "seen": seen, "px": px, "py": py, "warm": warm, "food": food,
                  "water": water, "stam": stam, "hp": hp, "inv": inv, "day": day, "mins": mins, "weather": weather,
                  "weather_left": weather_left, "torch_left": torch_left, "fires": fires, "chests": ch,
                  "regrow": regrow, "signal_lit": signal_lit, "ridge_x": ridge_x, "crash": [crash_x, crash_y],
                  "lake": lake, "opened": opened})


def load_game():
    global tile, gnd, seen, px, py, warm, food, water, stam, hp, inv, day, mins, weather, weather_left, torch_left
    global fires, chests, regrow, signal_lit, ridge_x, crash_x, crash_y, lake, state, opened, sig_i
    d = load("game", None)
    reset_player()
    tile = d["tile"]
    gnd = d["gnd"]
    seen = d["seen"]
    px = d["px"]
    py = d["py"]
    warm = d["warm"]
    food = d["food"]
    water = d["water"]
    stam = d["stam"]
    hp = d["hp"]
    for name in ITEMS:
        inv[name] = d["inv"].get(name, 0)
    day = d["day"]
    mins = d["mins"]
    weather = d["weather"]
    weather_left = d["weather_left"]
    torch_left = d["torch_left"]
    fires = d["fires"]
    chests = d["chests"]
    regrow = d["regrow"]
    signal_lit = d["signal_lit"]
    ridge_x = d["ridge_x"]
    crash_x = d["crash"][0]
    crash_y = d["crash"][1]
    lake = d["lake"]
    opened = d["opened"]
    sig_i = sig_tile()
    spawn_animals(14, 6)
    state = "play"


def give(name, n):
    # put n of an item in the bag; returns how many fitted
    room = BAG_MAX - inv[name]
    n = min(n, room)
    if n <= 0:
        say("bag_full", "")
        return 0
    inv[name] += n
    floater(px, py - 18, "+" + str(n), ICON[ITEMS.index(name)])
    return n


def has_all(cost):
    for c in cost:
        if inv[c[0]] < c[1]:
            return False
    return True


def craft(k):
    r = RECIPES[k]
    name = r[0]
    if name in TOOLS and inv[name] > 0:
        say("have_one", "")
        sfx(110, 0.12, "square")
        return False
    if not has_all(r[1]):
        say("missing", "")
        sfx(110, 0.12, "square")
        return False
    if inv[name] >= BAG_MAX:
        say("bag_full", "")
        return False
    for c in r[1]:
        inv[c[0]] -= c[1]
    inv[name] += 1
    say("crafted", " " + item_name(name))
    if name == "coat":
        say("coat_on", "")
    sfx(660, 0.06, "triangle")
    sfx(880, 0.08, "triangle")
    sparkle(px, py - 8, 10, 10)
    return True


def tile_ahead():
    # the tile next to yours, the way you face
    d = DIRS[face]
    return [int(px) // T + d[0], int(py) // T + d[1]]


def my_tile():
    return idx(int(px) // T, int(py) // T)


def fire_at(i):
    for f in fires:
        if f[0] == i:
            return f
    return None


def chest_at(i):
    for c in chests:
        if c[0] == i:
            return c
    return None


def lit_spots():
    # the pixel centres of every burning fire, the signal fire included
    out = []
    for f in fires:
        if f[1] > 0:
            out.append([(f[0] % W) * T + 8, (f[0] // W) * T + 8])
    if signal_lit:
        out.append([(sig_i % W) * T + 8, (sig_i // W) * T + 8])
    return out


def sig_tile():
    for y in range(1, 8):
        for x in range(ridge_x, ridge_x + 10):
            if tile[idx(x, y)] == SIGNAL:
                return idx(x, y)
    return -1


def near_fire(x, y, r):
    for s in lit_spots():
        if (s[0] - x) ** 2 + (s[1] - y) ** 2 < r * r:
            return True
    return False


def rest_spot():
    # resting needs a shelter or cabin (stood on or in front) within two tiles of a burning fire
    t = tile_ahead()
    cands = [my_tile(), idx(t[0], t[1])]
    for i in cands:
        if tile[i] == SHELTER or tile[i] == CABIN:
            for f in fires:
                if f[1] > 0 and abs(f[0] % W - i % W) <= 2 and abs(f[0] // W - i // W) <= 2:
                    return i
    return -1


def start_rest():
    global resting, rest_i, torch_lit
    i = rest_spot()
    if i < 0:
        say("rest_need", "")
        sfx(110, 0.12, "square")
        return False
    resting = True
    rest_i = i
    torch_lit = False
    go_inside()
    return True


def go_inside():
    # you sleep in the shelter, not beside it
    global px, py
    px = (rest_i % W) * T + 8.0
    py = (rest_i // W) * T + 8.0


def stop_rest(key):
    global resting
    resting = False
    say(key, "")
    sfx(330, 0.1, "triangle")


# ---------------- using things ----------------
def act():
    global swing_t, stam, fish_t, fish_i, hit_i, hit_n, state, menu_sel, opened, signal_lit, sig_i
    a = nearest_animal(24)
    t = tile_ahead()
    i = idx(t[0], t[1])
    k = tile[i] if inside(t[0], t[1]) else CLIFF
    if a is None and (k == FIRE or k == CHEST) and btnp(A):
        menu_sel = 0
        if k == FIRE:
            state = "fire"
            fire_i_set(i)
        else:
            state = "chest"
            chest_i_set(i)
        sfx(660, 0.04, "triangle")
        return
    if a is None and k == SIGNAL and btnp(A):
        if signal_lit:
            return
        if inv["torch"] == 0 and not torch_lit:
            say("need_torch", "")
            return
        signal_lit = True
        sig_i = i
        say("signal_lit", "")
        fanfare()
        sparkle(t[0] * T + 8, t[1] * T + 4, 30, 9)
        return
    if a is None and k == HOLE and btnp(A):
        if fish_t <= 0:
            fish_t = random.randint(150, 330) if inv["spear"] == 0 else random.randint(80, 190)
            fish_i = i
            say("fishing", "")
            sfx(300, 0.08, "sine")
        return
    if a is None and (tile[my_tile()] == SHELTER or tile[my_tile()] == CABIN or k == SHELTER or k == CABIN):
        if btnp(A):
            start_rest()
        return
    if swing_t > 0:
        return
    if stam < 5:
        if btnp(A):
            say("too_tired", "")
        return
    swing_t = 15
    stam -= 2.5
    if a is not None:
        strike(a)
        return
    if k == TREE:
        work(i, 2 if inv["axe"] > 0 else 5, "wood", 3 if inv["axe"] > 0 else 2, STUMP, 41)
    elif k == ROCK:
        work(i, 2 if inv["pick"] > 0 else 6, "stone", 3 if inv["pick"] > 0 else 2, CFLOOR if gnd[i] == 2 else SNOW, 37)
    elif k == ICE:
        if inv["pick"] == 0:
            say("need_pick", "")
            swing_t = 0
            stam += 2.5
            return
        work(i, 4, "", 0, HOLE, 51)
    elif k == BUSH:
        tile[i] = BARE
        regrow.append([i, BUSH, day + 2])
        give("berry", 3)
        chips(t[0] * T + 8, t[1] * T + 8, 6, 24)
        sfx(700, 0.05, "triangle")
    elif k == MUSH:
        tile[i] = CFLOOR
        regrow.append([i, MUSH, day + 3])
        give("mush", 2)
        sfx(700, 0.05, "triangle")
    elif k == BARE:
        say("berries_gone", "")
    elif k == CRATE:
        tile[i] = OPENED
        loot = CRATES[opened % len(CRATES)]
        opened += 1
        s = ""
        for l in loot:
            give(l[0], l[1])
            s = s + " " + str(l[1]) + " " + item_name(l[0])
        say("crate_found", s)
        chips(t[0] * T + 8, t[1] * T + 8, 8, 42)
        sfx(200, 0.1, "noise")
    elif k == OPENED:
        say("empty", "")
    else:
        swing_t = 6
        stam += 2.5
        if btnp(A):
            say("nothing", "")


def work(i, need, item, n, becomes, col):
    # one swing at a tree, a rock or the ice; the last swing breaks it
    global hit_i, hit_n, shake
    if hit_i != i:
        hit_i = i
        hit_n = 0
    hit_n += 1
    x = (i % W) * T + 8
    y = (i // W) * T + 8
    chips(x, y, 4, col)
    shake = max(shake, 2)
    sfx(160 + hit_n * 20, 0.05, "noise")
    if hit_n >= need:
        tile[i] = becomes
        hit_i = -1
        hit_n = 0
        chips(x, y, 10, col)
        if item != "":
            give(item, n)
        else:
            say("ice_cut", "")
        sfx(90, 0.15, "noise")


def nearest_animal(r):
    best = None
    bd = r * r
    for a in animals:
        d = (a.x - px) ** 2 + (a.y - py) ** 2
        if d < bd:
            bd = d
            best = a
    return best


def strike(a):
    global face, shake
    dx = a.x - px
    dy = a.y - py
    if abs(dx) > abs(dy):
        face = 3 if dx > 0 else 2
    else:
        face = 0 if dy > 0 else 1
    dmg = 3 if inv["spear"] > 0 else (2 if inv["axe"] > 0 else 1)
    a.hp -= dmg
    a.flash = 8
    d = max(1.0, math.sqrt(dx * dx + dy * dy))
    a.kx = dx / d * 3
    a.ky = dy / d * 3
    a.scared = 240
    shake = max(shake, 3)
    slash_t_set(a.x, a.y)
    sfx(140, 0.08, "square")
    bleed(a.x, a.y, 6)
    if a.hp <= 0:
        kill(a)


def kill(a):
    animals.remove(a)
    if a.kind == 0:
        give("meat", 1)
        give("fur", 1)
    elif a.kind == 1:
        give("meat", 3)
        give("fur", 2)
    else:
        give("meat", 2)
        give("fur", 2)
    bleed(a.x, a.y, 14)
    if GORE:
        if len(decals) > 30:
            decals.pop(0)
        decals.append([int(a.x) - 8, int(a.y) - 10])
    else:
        chips(a.x, a.y, 12, 7)
    sfx(90, 0.2, "saw")


def use_item(name):
    global food, water, hp, warm, torch_lit, torch_left, sick, state
    if name == "snow":
        water = min(100, water + 8)
        warm = max(0, warm - 5)
        say("snow_eat", "")
        sfx(800, 0.05, "noise")
        return
    if name in FOOD:
        f = FOOD[name]
        inv[name] -= 1
        food = min(100, food + f[0])
        water = min(100, water + f[1])
        hp = clamp(hp + f[2], 0, 100)
        if f[2] < 0:
            say("sick", "")
            sick = 60
            if hp <= 0:
                die("cause_food_sick")
        else:
            say("drank" if name == "water" else "ate", "")
        sfx(500, 0.05, "triangle")
        sfx(620, 0.05, "triangle")
        return
    if name == "torch":
        toggle_torch()
        return
    if name in PLACE:
        place(name)
        return


def place(name):
    global state
    t = tile_ahead()
    if not inside(t[0], t[1]):
        say("cant_place", "")
        return
    i = idx(t[0], t[1])
    if name == "signal" and gnd[i] != 1:
        say("signal_ridge", "")
        sfx(110, 0.12, "square")
        return
    if tile[i] != SNOW and tile[i] != CFLOOR or i == my_tile() or gnd[i] == 3:
        say("cant_place", "")
        sfx(110, 0.12, "square")
        return
    inv[name] -= 1
    tile[i] = PLACE[name]
    step_back()
    if name == "fire":
        fires.append([i, 240.0])
    if name == "chest":
        chests.append([i, {}])
    say("placed", "")
    chips(t[0] * T + 8, t[1] * T + 8, 10, 41)
    sfx(220, 0.15, "square")
    state = "play"


def step_back():
    # a solid thing built right in front of you pushes you back out of it
    global px, py
    d = DIRS[face]
    for k in range(10):
        if free_box(px, py, 5):
            return
        px -= d[0]
        py -= d[1]


def toggle_torch():
    global torch_lit, torch_left
    if torch_lit:
        torch_lit = False
        say("torch_off", "")
        return
    if inv["torch"] == 0:
        say("no_torch", "")
        return
    if torch_left <= 0:
        torch_left = TORCH_MIN
    torch_lit = True
    say("torch_on", "")
    sfx(400, 0.1, "noise")


# ---------------- the fire and the chest ----------------
def fire_i_set(i):
    global menu_fire
    menu_fire = i


def chest_i_set(i):
    global menu_chest
    menu_chest = i


def fire_options():
    out = ["f_wood", "f_meat", "f_fish", "f_snow"]
    if rest_near_fire(menu_fire) >= 0:
        out.append("f_rest")
    return out


def rest_near_fire(fi):
    for y in range(fi // W - 2, fi // W + 3):
        for x in range(fi % W - 2, fi % W + 3):
            if inside(x, y) and (tile[idx(x, y)] == SHELTER or tile[idx(x, y)] == CABIN):
                return idx(x, y)
    return -1


def fire_choose(o):
    global water, state, resting, rest_i, torch_lit
    f = fire_at(menu_fire)
    if o == "f_wood":
        if inv["wood"] == 0:
            say("missing", "")
            return
        if f[1] >= FUEL_MAX - 30:
            return
        inv["wood"] -= 1
        f[1] = min(FUEL_MAX, f[1] + FUEL_WOOD)
        say("wood_added", "")
        sparkle((menu_fire % W) * T + 8, (menu_fire // W) * T + 6, 8, 9)
        sfx(250, 0.1, "noise")
        return
    if f[1] <= 0:
        say("fire_out", "")
        sfx(110, 0.12, "square")
        return
    if o == "f_meat" or o == "f_fish":
        raw = "meat" if o == "f_meat" else "fish"
        if inv[raw] == 0:
            say("missing", "")
            return
        inv[raw] -= 1
        inv["cooked" if raw == "meat" else "cfish"] += 1
        say("cooked_it", "")
        sfx(600, 0.05, "noise")
        return
    if o == "f_snow":
        if give("water", 1) > 0:
            say("melted", "")
            sfx(900, 0.05, "sine")
        return
    if o == "f_rest":
        resting = True
        rest_i = rest_near_fire(menu_fire)
        torch_lit = False
        go_inside()
        state = "play"


def chest_items():
    c = chest_at(menu_chest)
    out = []
    for name in ITEMS:
        if inv[name] > 0 or c[1].get(name, 0) > 0:
            out.append(name)
    return out


def chest_move(name, n):
    # n > 0 stores n from the bag; n < 0 takes from the chest
    c = chest_at(menu_chest)
    have = c[1].get(name, 0)
    if n > 0:
        n = min(n, inv[name])
        inv[name] -= n
        c[1][name] = have + n
    else:
        n = min(-n, have, BAG_MAX - inv[name])
        inv[name] += n
        c[1][name] = have - n
    if n > 0:
        sfx(500, 0.03, "triangle")


# ---------------- the world going on ----------------
def world(dt):
    global mins, day, weather, weather_left, warm, food, water, stam, hp, torch_left, torch_lit, prev_night, sick
    global hurt_t, state, rescue_t
    old = mins
    mins += dt
    if mins >= 1440:
        mins -= 1440
        day += 1
        if day == WIN_DAY:
            say("rescue_day" if signal_lit else "need_signal", "")
    if old < 360 <= mins:
        morning()
    night = is_night()
    if night and not prev_night:
        say("night_falls", "")
        if day >= 2:
            sfx(180, 0.5, "sine")
    prev_night = night
    # weather
    weather_left -= dt
    if weather_left <= 0:
        r = random.random()
        pb = min(0.4, 0.06 + day * 0.03)
        nw = 2 if r < pb else (1 if r < pb + 0.35 else 0)
        if nw != weather:
            say(WEATHER[nw], "")
        weather = nw
        weather_left = random.randint(150, 420) * (0.6 if weather == 2 else 1.0)
    # fires burn down
    for f in fires:
        if f[1] > 0:
            f[1] -= dt
            if f[1] <= 0:
                f[1] = 0
                if near_fire_tile(f[0], 3):
                    say("fire_out", "")
    if torch_lit:
        torch_left -= dt
        if torch_left <= 0:
            inv["torch"] -= 1
            torch_lit = False
            torch_left = 0
            say("torch_out", "")
    # needs, per game hour
    h = dt / 60.0
    slow = 0.5 if resting else 1.0
    food = max(0.0, food - 4.0 * h * slow)
    water = max(0.0, water - 5.0 * h * slow)
    warm = clamp(warm + warmth_rate() * h, 0.0, 100.0)
    if resting:
        stam = min(100.0, stam + 40 * h)
    if food > 40 and water > 40 and warm > 40:
        hp = min(100.0, hp + (8.0 if resting else 3.0) * h)
    if food <= 0:
        hp -= 8.0 * h
        if hp <= 0:
            die("cause_food")
    if water <= 0:
        hp -= 10.0 * h
        if hp <= 0:
            die("cause_water")
    if warm <= 0:
        hp -= 15.0 * h
        if hp <= 0:
            die("cause_cold")
    if int(old) != int(mins):
        minute_tick()
    if day >= WIN_DAY and mins >= 8 * 60 and signal_lit and state == "play":
        state = "rescue"
        rescue_t = 0
        say("rescue", "")
        fanfare()


def near_fire_tile(i, r):
    return abs(i % W - int(px) // T) <= r and abs(i // W - int(py) // T) <= r


def warmth_rate():
    # warmth gained (positive) or lost per game hour where you stand
    if near_fire(px, py, FIRE_R):
        return 45.0
    cold = 10.0 if is_night() else 4.0
    i = my_tile()
    if weather == 1:
        cold += 2.0
    if weather == 2 and gnd[i] != 2:
        cold += 8.0
    cold *= 1.0 + (day - 1) * 0.06
    if inv["coat"] > 0:
        cold *= 0.6
    if tile[i] == CABIN:
        cold *= 0.25
    elif tile[i] == SHELTER:
        cold *= 0.45
    elif gnd[i] == 2:
        cold *= 0.5
    if torch_lit:
        cold -= 2.0
    return -max(0.5, cold)


def morning():
    global best
    for r in regrow:
        if r[2] <= day and (tile[r[0]] == BARE or tile[r[0]] == CFLOOR):
            tile[r[0]] = r[1]
    keep = []
    for r in regrow:
        if r[2] > day:
            keep.append(r)
    set_regrow(keep)
    n_r = 0
    n_d = 0
    for a in animals:
        if a.kind == 0:
            n_r += 1
        elif a.kind == 1:
            n_d += 1
    spawn_animals(max(0, 10 - n_r), max(0, 4 - n_d))
    if day > load("best", 0):
        save("best", day)
    save_game()
    say("morning", "")


def set_regrow(keep):
    global regrow
    regrow = keep


def minute_tick():
    # once a game minute: wolves come out at night (more as the days go on)
    wolves = 0
    for a in animals:
        if a.kind == 2:
            wolves += 1
    if is_night():
        cap = min(6, 1 + day // 2)
        if wolves < cap and random.random() < (0.012 + day * 0.002):
            if spawn_one(2, 9, 13) and wolves == 0:
                say("wolves", "")
    elif day >= 4 and wolves == 0 and random.random() < 0.0015 * day:
        spawn_one(2, 12, 16)


def spawn_animals(nr, nd):
    for k in range(nr):
        spawn_one(0, 8, 40)
    for k in range(nd):
        spawn_one(1, 10, 40)


def spawn_one(kind, rmin, rmax):
    ptx = int(px) // T
    pty = int(py) // T
    for t in range(30):
        x = random.randint(2, W - 3)
        y = random.randint(7, H - 3)
        d = max(abs(x - ptx), abs(y - pty))
        if d < rmin or d > rmax:
            continue
        if tile[idx(x, y)] != SNOW or gnd[idx(x, y)] != 0:
            continue
        if near_fire(x * T + 8, y * T + 8, FIRE_R + 24):
            continue
        a = obj()
        a.kind = kind
        a.x = x * T + 8.0
        a.y = y * T + 8.0
        a.hp = [1, 4, 6][kind]
        a.dx = 0.0
        a.dy = 0.0
        a.t = random.randint(0, 60)
        a.flash = 0
        a.kx = 0.0
        a.ky = 0.0
        a.scared = 0
        a.bite = 0
        a.face = 1
        a.wild = 0
        animals.append(a)
        return True
    return False


def animals_update():
    global hp, hurt_t, shake, resting
    ptx = int(px)
    pty = int(py)
    keep_away = lit_spots()
    for a in list(animals):
        far = max(abs(a.x - ptx), abs(a.y - pty))
        if a.kind == 2 and not is_night() and far > 12 * T:
            animals.remove(a)   # wolves slink off by day
            continue
        if far > 22 * T or (far > 12 * T and (tick + int(a.x)) % 4 != 0):
            continue   # far away, an animal only needs a look now and then
        if a.flash > 0:
            a.flash -= 1
        if a.scared > 0:
            a.scared -= 1
        if a.bite > 0:
            a.bite -= 1
        dx = px - a.x
        dy = py - a.y
        d = math.sqrt(dx * dx + dy * dy) + 0.01
        sp = 0.0
        if a.kind == 2:
            hunting = d < (14 * T if is_night() else 6 * T) and a.scared < 200
            if hunting:
                sp = 0.95 if weather != 2 else 0.8
                a.dx = dx / d
                a.dy = dy / d
                if d < 12 and a.bite == 0:
                    bite(a)
            elif not is_night() and a.scared == 0:
                sp = 1.0
                a.dx = -dx / d
                a.dy = -dy / d
            else:
                sp = 0.5
                wander(a)
        else:
            flee = d < (4 * T if a.kind == 0 else 5 * T) or a.scared > 0
            if flee and a.t < 150:
                sp = 1.35 if a.kind == 0 else 1.25
                a.dx = -dx / d
                a.dy = -dy / d
                a.t += 1
            else:
                if a.t >= 150:
                    a.t += 1
                    if a.t > 230:
                        a.t = 0
                sp = 0.3
                wander(a)
        nx = a.x + a.dx * sp + a.kx
        ny = a.y + a.dy * sp + a.ky
        a.kx *= 0.7
        a.ky *= 0.7
        if a.kind == 2:
            bad = False
            for s in keep_away:
                if (s[0] - nx) ** 2 + (s[1] - ny) ** 2 < (FIRE_R + 6) ** 2:
                    bad = True
            if bad:
                nx = a.x
                ny = a.y
        if free_box(nx, a.y, 5):
            a.x = nx
        if free_box(a.x, ny, 5):
            a.y = ny
        if abs(a.dx) > 0.1:
            a.face = 1 if a.dx > 0 else 0


def wander(a):
    a.t += 1
    if a.t % 90 == 0:
        r = random.random() * 6.283
        a.dx = math.cos(r)
        a.dy = math.sin(r)
        if random.random() < 0.3:
            a.dx = 0.0
            a.dy = 0.0


def bite(a):
    global hp, hurt_t, shake, resting
    a.bite = 70
    dmg = 9 + min(6, day // 2)
    hp -= dmg
    hurt_t = 20
    shake = 6
    bleed(px, py - 6, 5)
    sfx(120, 0.15, "saw")
    if resting:
        stop_rest("woke_hurt")
    else:
        say("hurt", "")
    if hp <= 0:
        die("cause_wolf")


def die(key):
    global state, cause, result
    if state == "end":
        return
    cause = key
    result = "lost"
    state = "end"
    if day > load("best", 0):
        save("best", day)
    save("game", None)
    sfx(110, 0.6, "saw")
    sfx(70, 0.9, "saw")


# ---------------- juice ----------------
def chips(x, y, n, col):
    for k in range(n):
        if len(parts) < 90:
            parts.append([x, y, random.random() * 2 - 1, random.random() * -2, 18 + random.randint(0, 12), col, 0.1])


def sparkle(x, y, n, col):
    for k in range(n):
        if len(parts) < 90:
            parts.append([x, y, random.random() * 1.6 - 0.8, random.random() * -1.2 - 0.3, 25 + random.randint(0, 20),
                          random.choice([col, 10, 7]), -0.01])


def bleed(x, y, n):
    # blood only while the player's GORE switch is on; otherwise a puff of snow
    if GORE:
        chips(x, y, n, random.choice([8, 54]))
    else:
        chips(x, y, n // 2, 7)


def slash_t_set(x, y):
    global slash
    slash = [x, y, 8]


def floater(x, y, s, icon):
    if len(floaters) < 8:
        floaters.append([x, y, s, icon, 50])


def fanfare():
    global shake
    sfx(523, 0.12, "square")
    sfx(659, 0.12, "square")
    sfx(784, 0.3, "square")
    shake = max(shake, 3)


def age_juice():
    global parts, floaters, slash
    keep = []
    for p in parts:
        p[0] += p[2]
        p[1] += p[3]
        p[3] += 0.12 + p[6]
        p[4] -= 1
        if p[4] > 0:
            keep.append(p)
    parts = keep
    keep = []
    for f in floaters:
        f[1] -= 0.4
        f[4] -= 1
        if f[4] > 0:
            keep.append(f)
    floaters = keep
    if slash[2] > 0:
        slash[2] -= 1
    for f in flakes:
        f[0] += f[2] * (3 if weather == 2 else 1)
        f[1] += f[3] * (2 if weather == 2 else 1)
        if f[1] > 180:
            f[1] -= 184
        if f[0] > 320:
            f[0] -= 324
        if f[0] < -4:
            f[0] += 324


# ---------------- input ----------------
state = "title"
tick = 0
menu = 0
menu_sel = 0
menu_fire = -1
menu_chest = -1
rest_i = -1
sig_i = -1
gen = 0
tile = []
gnd = []
seen = []
lake = [0, 0, 1, 1]
forests = []
rocks = []
caves = []
crash_x = 0
crash_y = 0
ridge_x = 0
holes = 0
parts = []
floaters = []
decals = []
slash = [0, 0, 0]
flakes = []
for k in range(60):
    flakes.append([random.randint(0, 320), random.randint(0, 180), random.random() * 0.6 - 0.1, 0.4 + random.random() * 0.6])
shake = 0
msg = ""
msg_t = 0
result = ""
cam_x = 0
cam_y = 0
reset_player()
has_save = load("game", None) is not None


def any_key():
    return btnp(A) or btnp(B) or btnp(C) or btnp(D) or btnp(START) or btnp(LEFT) or btnp(RIGHT) or btnp(UP) or btnp(DOWN)


def play_input():
    global px, py, face, walk, state, menu_sel, fish_t, swing_t, stam, sick
    if swing_t > 0:
        swing_t -= 1
    dx = (1 if btn(RIGHT) else 0) - (1 if btn(LEFT) else 0)
    dy = (1 if btn(DOWN) else 0) - (1 if btn(UP) else 0)
    if dx != 0 or dy != 0:
        if dy != 0 and (dx == 0 or btnp(UP) or btnp(DOWN)):
            face = 0 if dy > 0 else 1
        elif dx != 0:
            face = 3 if dx > 0 else 2
        sp = 1.3
        if weather == 2 and gnd[my_tile()] != 2:
            sp *= 0.75
        if stam < 20 or warm < 15:
            sp *= 0.75
        if dx != 0 and dy != 0:
            sp *= 0.75
        if fish_t > 0:
            fish_t = 0
            say("lost_fish", "")
        moved = False
        if free_box(px + dx * sp, py, 5):
            px += dx * sp
            moved = True
        elif dy == 0:
            nudge(0)
        if free_box(px, py + dy * sp, 5):
            py += dy * sp
            moved = True
        elif dx == 0:
            nudge(1)
        if moved:
            walk += 1
    if btn(A):
        act()
    stam = min(100.0, stam + (0.1 if food > 15 and warm > 15 else 0.04))
    if btnp(B):
        state = "craft"
        menu_sel = 0
        sfx(660, 0.04, "triangle")
    elif btnp(C):
        state = "bag"
        menu_sel = 0
        sfx(660, 0.04, "triangle")
    elif btnp(D):
        toggle_torch()
    elif btnp(START):
        state = "map"
        sfx(660, 0.04, "triangle")
    fishing()


def nudge(axis):
    # slide round corners: move toward the middle of the tile you are in
    global px, py
    if axis == 0:
        c = (int(py) // T) * T + 8
        if abs(py - c) > 0.5 and free_box(px, py + (0.6 if c > py else -0.6), 5):
            py += 0.6 if c > py else -0.6
    else:
        c = (int(px) // T) * T + 8
        if abs(px - c) > 0.5 and free_box(px + (0.6 if c > px else -0.6), py, 5):
            px += 0.6 if c > px else -0.6


def fishing():
    global fish_t
    if fish_t <= 0:
        return
    fish_t -= 1
    if fish_t % 40 == 0:
        x = (fish_i % W) * T + 8
        y = (fish_i // W) * T + 8
        chips(x, y, 2, 51)
    if fish_t == 0:
        if random.random() < 0.85:
            give("fish", 1)
            say("caught", "")
            sfx(880, 0.06, "sine")
            sfx(1100, 0.08, "sine")
            chips((fish_i % W) * T + 8, (fish_i // W) * T + 8, 10, 51)
        else:
            say("lost_fish", "")


def rest_update():
    # resting: the world runs fast until you get up or something needs you
    if any_key():
        stop_rest("woke")
        return
    if food < 15:
        stop_rest("woke_hungry")
    elif water < 15:
        stop_rest("woke_thirsty")
    elif warm < 25:
        stop_rest("woke_cold")
    else:
        lit = False
        for f in fires:
            if f[1] > 0 and abs(f[0] % W - rest_i % W) <= 2 and abs(f[0] // W - rest_i // W) <= 2:
                lit = True
                if f[1] < 40:
                    stop_rest("fire_low")
                    return
        if not lit:
            stop_rest("fire_out")


def menu_input(n):
    global menu_sel
    if n == 0:
        return
    if btnp(UP):
        menu_sel = (menu_sel - 1) % n
        sfx(500, 0.02, "triangle")
    if btnp(DOWN):
        menu_sel = (menu_sel + 1) % n
        sfx(500, 0.02, "triangle")
    menu_sel = clamp(menu_sel, 0, n - 1)


def bag_list():
    out = []
    for name in ITEMS:
        if inv[name] > 0:
            out.append(name)
    out.append("snow")
    return out


def update():
    global tick, state, menu, msg_t, shake, has_save, hurt_t, rescue_t, result, menu_sel
    tick += 1
    if msg_t > 0:
        msg_t -= 1
    if shake > 0:
        shake -= 1
    if hurt_t > 0:
        hurt_t -= 1
    age_juice()
    if state == "title":
        n = 2 if has_save else 1
        if btnp(UP) or btnp(DOWN):
            menu = (menu + 1) % n
        if btnp(A) or btnp(START):
            if has_save and menu == 0:
                load_game()
            else:
                new_game()
            sfx(440, 0.1, "triangle")
        return
    if state == "making":
        make_world()
        return
    if state == "end":
        if btnp(A) or btnp(START):
            state = "title"
            menu = 0
            has_save = load("game", None) is not None
        return
    if state == "rescue":
        rescue_t += 1
        if rescue_t > 330:
            state = "end"
            result = "won"
            save("wins", load("wins", 0) + 1)
            if day > load("best", 0):
                save("best", day)
            save("game", None)
            fanfare()
        return
    if state == "craft":
        menu_input(len(RECIPES))
        if btnp(A):
            craft(menu_sel)
        if btnp(B) or btnp(START):
            state = "play"
        return
    if state == "bag":
        items = bag_list()
        menu_input(len(items))
        if btnp(A):
            use_item(items[menu_sel])
            menu_sel = clamp(menu_sel, 0, len(bag_list()) - 1)
        if btnp(C) or btnp(B) or btnp(START):
            state = "play"
        return
    if state == "fire":
        opts = fire_options()
        menu_input(len(opts))
        if btnp(A):
            fire_choose(opts[menu_sel])
        if btnp(B) or btnp(START):
            state = "play"
        return
    if state == "chest":
        items = chest_items()
        menu_input(len(items))
        if len(items) > 0:
            name = items[menu_sel]
            if btnp(LEFT):
                chest_move(name, -1)
            if btnp(RIGHT):
                chest_move(name, 1)
            if btnp(A):
                for it in items:
                    if PLACE.get(it, -1) == -1 and not (it in TOOLS) and it != "torch":
                        chest_move(it, inv[it])
        if btnp(B) or btnp(START):
            state = "play"
        return
    if state == "map":
        if btnp(START) or btnp(B) or btnp(A):
            state = "play"
        return
    # playing
    if resting:
        rest_update()
        if resting:
            world(REST_SPEED if is_night() or mins < 7 * 60 else 1.0)
            animals_update()
        return
    play_input()
    if state == "play":
        world(1.0 / MIN_FRAMES)
        animals_update()
        if tick % 8 == 0:
            look_around()


def look_around():
    tx = int(px) // T
    ty = int(py) // T
    for y in range(max(0, ty - 6), min(H, ty + 7)):
        for x in range(max(0, tx - 9), min(W, tx + 10)):
            seen[idx(x, y)] = 1


# ---------------- drawing ----------------
def ambient():
    h = hour()
    if 7 <= h < 18:
        a = 1.0
    elif 5 <= h < 7:
        a = 0.2 + (h - 5) * 0.4
    elif 18 <= h < 20:
        a = 1.0 - (h - 18) * 0.4
    else:
        a = 0.2
    if weather == 2:
        a -= 0.2
    elif weather == 1:
        a -= 0.05
    return clamp(a, 0.15, 1.0)


def draw_world():
    global cam_x, cam_y
    cam_x = clamp(int(px) - 160, 0, W * T - 320)
    cam_y = clamp(int(py) - 96, 0, H * T - 180)
    ox = cam_x
    oy = cam_y
    if shake > 0:
        ox += random.randint(-2, 2)
        oy += random.randint(-2, 2)
    x0 = ox // T
    y0 = oy // T
    anim = (tick // 8) % 2
    cls(39)
    for ty in range(y0, min(H, y0 + 13)):
        for tx in range(x0, min(W, x0 + 21)):
            i = idx(tx, ty)
            sx = tx * T - ox
            sy = ty * T - oy
            g = gnd[i]
            if g == 0:
                if (tx * 7 + ty * 3) % 11 == 0:
                    spr(1, sx, sy)
                else:
                    # plain snow is the cleared screen plus a few specks (much cheaper than a sprite)
                    h = (tx * 37 + ty * 91) % 16
                    pset(sx + h, sy + (h * 7) % 16, 7)
                    pset(sx + (h * 5 + 3) % 16, sy + (h * 3 + 9) % 16, 6)
                    pset(sx + (h * 11 + 7) % 16, sy + (h + 5) % 16, 7)
            else:
                spr(GROUND[g], sx, sy)
            k = tile[i]
            if k == SNOW or k == ICE or k == CFLOOR:
                continue
            if k == TREE:
                spr(2 + (tx + ty) % 2, sx, sy)
            elif k == ROCK:
                spr(5 if (tx + ty * 3) % 2 == 0 else 31, sx, sy)
            elif k == FIRE:
                f = fire_at(i)
                if f is not None and f[1] > 0:
                    spr(21 + anim, sx, sy)
                else:
                    spr(23, sx, sy)
            elif k == SIGNAL:
                spr(28 + anim if signal_lit else 27, sx, sy)
            else:
                spr(TOP[k], sx, sy)
    for d in decals:
        if -16 < d[0] - ox < 320 and -16 < d[1] - oy < 180:
            spr(30, d[0] - ox, d[1] - oy)
    if fish_t > 0:
        bob = (tick // 10) % 2
        line(int(px) - ox + 4, int(py) - oy - 6, (fish_i % W) * T + 8 - ox, (fish_i // W) * T + 7 + bob - oy, 6)
    for a in animals:
        sx = int(a.x) - ox - 8
        sy = int(a.y) - oy - 11
        if -16 < sx < 320 and -16 < sy < 180:
            fr = (tick // 10) % 2 if (abs(a.dx) + abs(a.dy) > 0.1) else 0
            if a.flash > 0 and a.flash % 4 < 2:
                rectfill(sx + 3, sy + 6, 10, 8, 7)
            else:
                spr(38 + a.kind * 2 + fr, sx, sy, a.face == 0)
    draw_player(ox, oy)
    for p in parts:
        pset(int(p[0]) - ox, int(p[1]) - oy, p[5])
    if slash[2] > 0:
        spr(47, int(slash[0]) - ox - 8, int(slash[1]) - oy - 12, slash[2] % 4 < 2)
    return [ox, oy]


def draw_player(ox, oy):
    if state == "rescue" and rescue_t > 230:
        return   # aboard
    sx = int(px) - ox - 8
    sy = int(py) - oy - 11
    fr = (walk // 8) % 2
    if resting:
        sx = (rest_i % W) * T - ox
        sy = (rest_i // W) * T - oy - 2
        spr(34, sx, sy)
        z = (tick // 30) % 3
        text("z", sx + 10 + z * 2, sy - 4 - z * 3, 7)
        return
    if face == 0:
        spr(32 + fr, sx, sy)
    elif face == 1:
        spr(34 + fr, sx, sy)
    else:
        spr(36 + fr, sx, sy, face == 2)
    if inv["coat"] > 0:
        line(sx + 4, sy + 8, sx + 4, sy + 11, 42)
        line(sx + 11, sy + 8, sx + 11, sy + 11, 42)
    if torch_lit:
        tx = sx + (2 if face == 2 else 13)
        line(tx, sy + 10, tx, sy + 5, 41)
        circfill(tx, sy + 3, 2, 9 if tick % 6 < 3 else 10)
        pset(tx, sy + 1 - (tick // 4) % 3, 10)
    if swing_t > 10:
        d = DIRS[face]
        hx = sx + 8 + d[0] * 10
        hy = sy + 8 + d[1] * 10
        icon = 61 if inv["axe"] > 0 else 63
        sspr((icon % 8) * 16, (icon // 8) * 16, 16, 16, hx - 5, hy - 5, 10, 10)


def draw_dark(ox, oy):
    amb = ambient()
    in_cave = gnd[my_tile()] == 2
    if amb > 0.95 and not in_cave:
        return
    lights = []
    for s in lit_spots():
        sx = s[0] - ox
        sy = s[1] - oy
        r = 88 + math.sin(tick * 0.2 + sx) * 3
        if -r < sx < 320 + r and -r < sy < 180 + r:
            lights.append([sx, sy, r * r])
    if torch_lit:
        r = 74 + math.sin(tick * 0.3) * 3
        lights.append([int(px) - ox, int(py) - oy - 6, r * r])
    lights.append([int(px) - ox, int(py) - oy - 6, 26 * 26])
    for cy in range(0, 184, 8):
        run = -1
        for cx in range(0, 328, 8):
            v = amb
            if in_cave:
                gi = gnd[idx(clamp((cx + ox) // T, 0, W - 1), clamp((cy + oy) // T, 0, H - 1))]
                if gi == 2:
                    v = min(v, 0.3)
            if v < 0.95:
                for l in lights:
                    ddx = cx + 4 - l[0]
                    ddy = cy + 4 - l[1]
                    d2 = ddx * ddx + ddy * ddy
                    if d2 < l[2]:
                        v = max(v, 1.15 - d2 / l[2])
            lv = int((1.0 - v) * 4 + 0.5)
            if lv >= 4:
                if run < 0:
                    run = cx
                continue
            if run >= 0:
                rectfill(run, cy, cx - run, 8, 48)
                run = -1
            if lv > 0:
                c = 43 + lv
                sspr((c % 8) * 16, (c // 8) * 16, 8, 8, cx, cy, 8, 8)
        if run >= 0:
            rectfill(run, cy, 328 - run, 8, 48)


def eyes(ox, oy):
    # wolves' eyes catch the light in the dark
    if ambient() > 0.6:
        return
    for a in animals:
        if a.kind == 2:
            sx = int(a.x) - ox - 8 + (12 if a.face == 1 else 3)
            sy = int(a.y) - oy - 11 + 7
            if 0 <= sx < 320 and 0 <= sy < 180:
                pset(sx, sy, 10)
                pset(sx + (-2 if a.face == 1 else 2), sy, 58)


def draw_flakes():
    if weather == 0:
        return
    n = 60 if weather == 2 else 30
    c = 7 if ambient() > 0.5 else 13
    for k in range(n):
        f = flakes[k]
        if weather == 2:
            line(int(f[0]), int(f[1]), int(f[0]) - 3, int(f[1]) - 1, c)
        else:
            pset(int(f[0]), int(f[1]), c)
    if weather == 2 and tick % 3 == 0:
        for k in range(12):
            pset(random.randint(0, 319), random.randint(0, 179), 39)


def bar(x, y, v, icon, col):
    sspr((icon[0] % 8) * 16 + icon[1], (icon[0] // 8) * 16 + icon[2], 8, 8, x, y, 8, 8)
    rectfill(x + 10, y + 1, 26, 6, 33)
    w = int(clamp(v, 0, 100) * 26 / 100)
    c = col
    if v < 25 and (tick // 15) % 2 == 0:
        c = 8
    rectfill(x + 10, y + 1, w, 6, c)
    rect(x + 9, y, 28, 8, 0)


def hhmm():
    h = int(mins) // 60
    m = int(mins) % 60
    return ("0" if h < 10 else "") + str(h) + ":" + ("0" if m < 10 else "") + str(m)


def draw_hud():
    rectfill(0, 0, 320, 11, 17)
    bar(2, 2, hp, [66, 0, 0], 8)
    bar(40, 2, warm, [66, 8, 0], 9)
    bar(78, 2, food, [66, 0, 8], 42)
    bar(116, 2, water, [66, 8, 8], 12)
    bar(154, 2, stam, [67, 0, 0], 10)
    text(tr("day") + " " + str(day), 200, 2, 7)
    text(hhmm(), 258, 2, 6)
    wi = [67, 8, 0] if not is_night() else [67, 0, 8]
    if weather > 0:
        wi = [67, 8, 8]
    sspr((wi[0] % 8) * 16 + wi[1], (wi[0] // 8) * 16 + wi[2], 8, 8, 306, 2, 8, 8)
    # what A does here, and the torch
    hint = action_hint() if not resting else ""
    if hint != "":
        w = text(hint, 0, -20, 0)
        rectfill(2, 168, w + 4, 11, 17)
        text(hint, 4, 170, 10)
    if torch_lit:
        rectfill(268, 168, 50, 11, 17)
        sspr(0, 128, 16, 16, 270, 168, 10, 10)
        text(str(int(torch_left) // 60) + "h", 284, 170, 9)
    if msg_t > 0:
        w = text(msg, 0, -20, 0)
        rectfill(160 - w // 2 - 3, 150, w + 6, 12, 0)
        text(msg, 160 - w // 2, 152, 7 if msg_t > 20 or tick % 4 < 2 else 6)
    for f in floaters:
        sx = int(f[0]) - cam_x
        sy = int(f[1]) - cam_y
        ic = f[3]
        sspr((ic % 8) * 16, (ic // 8) * 16, 16, 16, sx - 10, sy, 9, 9)
        text(f[2], sx, sy + 1, 10)
    if hurt_t > 0:
        c = 8
        rect(0, 0, 320, 180, c)
        rect(1, 1, 318, 178, c)
        if hurt_t > 10:
            rect(2, 2, 316, 176, 24)
    if warm < 20 and tick % 40 < 20:
        rect(0, 12, 320, 156, 51)


def action_hint():
    if fish_t > 0:
        return tr("fishing")
    if nearest_animal(24) is not None:
        return tr("a_attack")
    t = tile_ahead()
    if not inside(t[0], t[1]):
        return ""
    k = tile[idx(t[0], t[1])]
    if k == TREE:
        return tr("a_chop")
    if k == ROCK:
        return tr("a_mine")
    if k == BUSH or k == MUSH:
        return tr("a_pick")
    if k == CRATE:
        return tr("a_search")
    if k == HOLE:
        return tr("a_fish")
    if k == ICE and inv["pick"] > 0:
        return tr("a_cut")
    if k == FIRE:
        return tr("a_fire")
    if k == CHEST:
        return tr("a_chest")
    if k == SIGNAL and not signal_lit:
        return tr("a_light")
    if k == SHELTER or k == CABIN or tile[my_tile()] == SHELTER or tile[my_tile()] == CABIN:
        return tr("a_rest")
    return ""


def panel(title, h):
    rectfill(10, 14, 300, h, 17)
    rect(10, 14, 300, h, 13)
    rect(11, 15, 298, h - 2, 1)
    text(title, 18, 19, 10)


def icon8(name, x, y):
    ic = ICON[ITEMS.index(name)]
    sspr((ic % 8) * 16, (ic // 8) * 16, 16, 16, x, y, 10, 10)


def draw_craft():
    panel(tr("craft_title"), 156)
    for k in range(len(RECIPES)):
        r = RECIPES[k]
        y = 32 + k * 11
        ok = has_all(r[1]) and not (r[0] in TOOLS and inv[r[0]] > 0)
        if k == menu_sel:
            rectfill(34, y - 1, 252, 11, 1)
        icon8(r[0], 38, y - 1)
        text(item_name(r[0]), 52, y + 1, 7 if ok else 5)
        x = 170
        for c in r[1]:
            icon8(c[0], x, y - 1)
            text(str(c[1]), x + 11, y + 1, 11 if inv[c[0]] >= c[1] else 8)
            x += 29
        if r[0] in TOOLS and inv[r[0]] > 0:
            text("*", 160, y + 1, 11)
    text(tr("d_" + RECIPES[menu_sel][0]), 18, 145, 6)
    text(tr("craft_keys"), 18, 157, 13)


def draw_bag():
    items = bag_list()
    panel(tr("bag_title"), 156)
    first = max(0, menu_sel - 9)
    for k in range(first, min(len(items), first + 10)):
        name = items[k]
        y = 32 + (k - first) * 11
        if k == menu_sel:
            rectfill(34, y - 1, 252, 11, 1)
        if name == "snow":
            sspr(0, 0, 16, 16, 38, y - 1, 10, 10)
            text(tr("i_snow"), 52, y + 1, 7)
        else:
            icon8(name, 38, y - 1)
            text(item_name(name), 52, y + 1, 7)
            text(str(inv[name]), 200, y + 1, 10)
    if first > 0:
        text("^", 270, 32, 13)
    if first + 10 < len(items):
        text("v", 270, 130, 13)
    sel = items[menu_sel]
    text(use_text(sel), 18, 145, 6)
    text(tr("bag_keys"), 18, 157, 13)


def use_text(name):
    if name == "water":
        return tr("use_drink")
    if name == "snow" or name in FOOD:
        return tr("use_eat")
    if name in PLACE:
        return tr("use_place")
    if name == "torch":
        return tr("use_torch")
    if name == "coat":
        return tr("use_worn")
    if name in TOOLS:
        return tr("use_tool")
    return tr("use_none")


def draw_fire():
    opts = fire_options()
    f = fire_at(menu_fire)
    panel(tr("fire_title"), 110)
    for k in range(len(opts)):
        y = 34 + k * 12
        if k == menu_sel:
            rectfill(34, y - 2, 252, 12, 1)
        text(tr(opts[k]), 44, y, 7)
    text(item_name("wood") + " " + str(inv["wood"]), 180, 34, 10)
    text(item_name("meat") + " " + str(inv["meat"]), 180, 46, 10)
    text(item_name("fish") + " " + str(inv["fish"]), 180, 58, 10)
    text(item_name("water") + " " + str(inv["water"]), 180, 70, 10)
    text(tr("fuel"), 44, 98, 6)
    rectfill(100, 99, 120, 6, 33)
    rectfill(100, 99, int(f[1] * 120 / FUEL_MAX), 6, 9)
    text(str(int(f[1]) // 60) + "h", 226, 98, 9)
    text(tr("fire_keys"), 44, 110, 13)


def draw_chest():
    items = chest_items()
    c = chest_at(menu_chest)
    panel(tr("chest_title"), 156)
    text(tr("chest_bag"), 182, 19, 6)
    text(tr("chest_box"), 230, 19, 6)
    first = max(0, menu_sel - 9)
    for k in range(first, min(len(items), first + 10)):
        name = items[k]
        y = 32 + (k - first) * 11
        if k == menu_sel:
            rectfill(34, y - 1, 252, 11, 1)
        icon8(name, 38, y - 1)
        text(item_name(name), 52, y + 1, 7)
        text(str(inv[name]), 190, y + 1, 10)
        text(str(c[1].get(name, 0)), 238, y + 1, 11)
    text(tr("chest_keys"), 18, 157, 13)


def draw_map():
    rectfill(0, 0, 320, 180, 17)
    ox = 10
    oy = 26
    text(tr("map_title"), 10, 8, 10)
    for y in range(H):
        for x in range(W):
            i = idx(x, y)
            if seen[i] == 0:
                continue
            k = tile[i]
            c = 39
            if k == TREE:
                c = 45
            elif k == ROCK or k == CLIFF or k == CWALL:
                c = 35
            elif gnd[i] == 3:
                c = 51
            elif gnd[i] == 1:
                c = 6
            elif gnd[i] == 2:
                c = 33
            elif k >= CRATE and k <= WING:
                c = 8
            elif k >= FIRE:
                c = 9
            rectfill(ox + x * 2, oy + y * 2, 2, 2, c)
    rect(ox - 1, oy - 1, 130, 130, 13)
    rect(ox + ridge_x * 2 - 1, oy + 1, 22, 13, 10)
    text(tr("ridge"), ox + ridge_x * 2 + 22, oy + 3, 10)
    if tick % 20 < 14:
        rectfill(ox + int(px) // T * 2 - 1, oy + int(py) // T * 2 - 1, 4, 4, 8)
    x = 146
    text(tr("day") + " " + str(day) + "  " + hhmm(), x, 30, 7)
    text(tr("map_goal1"), x, 50, 7)
    text(str(min(day, WIN_DAY)) + " / " + str(WIN_DAY), x + 8, 60, 11 if day >= WIN_DAY else 6)
    text(tr("map_goal2"), x, 78, 7)
    text(tr("map_done") if signal_lit else "-", x + 8, 88, 11 if signal_lit else 6)
    text(tr("best") + " " + str(load("best", 0)), x, 120, 6)
    text(tr("map_keys"), x, 160, 13)


def draw_title():
    cls(48)
    for k in range(40):
        pset((k * 83) % 320, (k * 37) % 70, 7 if k % 3 else 51)
    # mountains and a snowy valley
    for x in range(0, 320, 4):
        h = 50 + int(math.sin(x * 0.03) * 12 + math.sin(x * 0.011 + 1) * 10)
        rectfill(x, 140 - h, 4, h, 34)
        rectfill(x, 140 - h, 4, 3, 7)
    rectfill(0, 140, 320, 40, 39)
    for k in range(9):
        spr(2 + k % 2, 10 + k * 34, 126)
    spr(17, 140, 132)
    spr(18, 124, 132)
    spr(19, 156, 132)
    spr(21 + (tick // 8) % 2, 190, 134)
    for f in flakes:
        pset(int(f[0]), int(f[1]), 7)
    w = text(tr("title"), 0, -20, 0)
    for d in DIRS:
        text(tr("title"), 160 - w // 2 + d[0], 22 + d[1], 49)
    text(tr("title"), 160 - w // 2, 22, 7)
    w = text(tr("tagline"), 0, -20, 0)
    text(tr("tagline"), 160 - w // 2, 38, 7)
    w = text(tr("tagline2"), 0, -20, 0)
    text(tr("tagline2"), 160 - w // 2, 48, 6)
    if has_save:
        text(("> " if menu == 0 else "  ") + tr("continue"), 116, 66, 10 if menu == 0 else 6)
        text(("> " if menu == 1 else "  ") + tr("new_game"), 116, 78, 10 if menu == 1 else 6)
    else:
        text("> " + tr("new_game"), 116, 72, 10)
    rectfill(14, 150, 292, 28, 17)
    text(tr("keys1"), 20, 152, 13)
    text(tr("keys2"), 20, 162, 13)
    s = tr("best") + " " + str(load("best", 0)) + "   " + tr("wins") + " " + str(load("wins", 0))
    w = text(s, 0, -20, 0)
    rectfill(160 - w // 2 - 4, 92, w + 8, 12, 17)
    text(s, 160 - w // 2, 94, 6)


def draw_rest():
    # resting: the camp by firelight while the hours fly by
    dayish = ambient()
    cls(48 if dayish < 0.5 else 49)
    for k in range(30):
        pset((k * 83 + tick // 3) % 320, (k * 37) % 120 + 14, 7 if dayish < 0.5 else 51)
    rectfill(0, 120, 320, 60, 33 if dayish < 0.5 else 38)
    sspr((24 if tile[rest_i] == SHELTER else 25) % 8 * 16, 48, 16, 16, 110, 72, 48, 48)
    sspr((21 + (tick // 8) % 2) % 8 * 16, 32, 16, 16, 172, 88, 32, 32)
    rectfill(172, 118, 32, 2, 25 if tick % 10 < 5 else 9)
    text("z", 150 + (tick // 20) % 3 * 3, 70 - (tick // 20) % 3 * 4, 7)
    w = text(hhmm(), 0, -20, 0)
    text(hhmm(), 160 - w // 2, 30, 10)
    w = text(tr("resting"), 0, -20, 0)
    text(tr("resting"), 160 - w // 2, 134, 7)


def draw_rescue(o):
    # the helicopter, guided by the signal fire, comes down beside you, takes you aboard and lifts off
    t = rescue_t
    tx = int(px) - o[0] - 34
    ty = int(py) - o[1] - 30
    if t < 200:
        k = t / 200.0
        hx = -40 + (tx + 40) * k
        hy = ty - 60 * (1 - k)
    elif t < 260:
        hx = tx
        hy = ty + math.sin(t * 0.2)
    else:
        hx = tx + (t - 260) * 3
        hy = ty - (t - 260) * 2
    spr(68, int(hx), int(hy), False, 2, 2)
    if (tick // 2) % 2 == 0:
        line(int(hx), int(hy) + 4, int(hx) + 31, int(hy) + 4, 7)
    if t < 260 and t % 6 == 0:
        chips(int(hx) + o[0] + 16, int(hy) + o[1] + 22, 3, 7)
    w = text(tr("rescue"), 0, -20, 0)
    rectfill(160 - w // 2 - 4, 150, w + 8, 13, 0)
    text(tr("rescue"), 160 - w // 2, 153, 10)


def draw_end():
    cls(17)
    won = result == "won"
    for f in flakes:
        pset(int(f[0]), int(f[1]), 7 if won else 6)
    w = text(tr("end_" + result), 0, -20, 0)
    text(tr("end_" + result), 160 - w // 2, 40, 11 if won else 8)
    if not won:
        w = text(tr(cause), 0, -20, 0)
        text(tr(cause), 160 - w // 2, 56, 7)
    else:
        spr(68, 144, 54, False, 2, 2)
    text(tr("days") + " " + str(day - 1 if not won else WIN_DAY - 1), 90, 100, 7)
    text(tr("best") + " " + str(load("best", 0)), 90, 112, 6)
    text(tr("wins") + " " + str(load("wins", 0)), 90, 124, 6)
    text(tr("press"), 90, 150, 13)


def draw():
    if state == "title":
        draw_title()
        return
    if state == "making":
        cls(48)
        text(tr("making"), 160 - len(tr("making")) * 4, 86, 7)
        rectfill(110, 100, gen * 10, 4, 51)
        return
    if state == "end":
        draw_end()
        return
    if state == "map":
        draw_map()
        return
    if resting:
        draw_rest()
        draw_hud()
        return
    o = draw_world()
    draw_dark(o[0], o[1])
    eyes(o[0], o[1])
    draw_flakes()
    if state == "rescue":
        draw_rescue(o)
        return
    draw_hud()
    if state == "craft":
        draw_craft()
    elif state == "bag":
        draw_bag()
    elif state == "fire":
        draw_fire()
    elif state == "chest":
        draw_chest()
