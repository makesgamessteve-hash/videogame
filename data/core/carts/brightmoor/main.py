# Brightmoor - a town builder for the KITE-32, written in KITE Python.
# Lay roads, zone land for homes, shops and industry, and give it power and water. The zones
# grow by themselves when people want to live and work there. Keep the budget positive and
# reach 2,000 citizens to make Brightmoor a city to remember.
#
# Arrows or mouse: move the cursor.  A or click: build (hold to paint).  B: choose a tool.
# C: overlay (power, water, land value, pollution).  D: speed.  START: budget and taxes.
import math
import random

W = 48
H = 32
T = 16
VW = 20
VH = 9
MAP_Y = 10
WIN_POP = 2000
TOWN = 250
CITY = 1000

# kinds of tile (the tools build the kind with the same number; tool 0 bulldozes)
EMPTY = 0
ROAD = 1
RES = 2
COM = 3
IND = 4
PLANT = 5
LINE = 6
TOWER = 7
PARK = 8
SCHOOL = 9
CLINIC = 10
FIRE = 11
POLICE = 12
STADIUM = 13
RUBBLE = 14

TOOLS = ["bulldoze", "road", "res", "com", "ind", "plant", "line", "tower", "park", "school", "clinic", "firest",
         "police", "stadium"]
COST = [5, 10, 20, 20, 20, 800, 5, 300, 60, 450, 450, 500, 500, 2000]
UPKEEP = [0, 0, 0, 0, 0, 15, 0, 5, 1, 10, 10, 10, 10, 25, 0]
NEED = [0, 0, 0, 0, 0, 0, 0, 0, 0, TOWN, TOWN, 0, TOWN, CITY]
RADIUS = [0, 0, 0, 0, 0, 0, 0, 7, 3, 8, 8, 9, 8, 12]
ICON = [31, 6, 8, 12, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 7]
CAP = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 10, 25, 50], [0, 6, 15, 30], [0, 8, 20, 36]]
PLANT_CAP = 140
SPEEDS = [0, 4, 12, 48]          # tiles looked at per frame; a month is one look at every tile
OVERLAYS = ["ov_none", "ov_power", "ov_water", "ov_value", "ov_pollution"]
VALUE_COL = [53, 54, 9, 10, 26, 11]
ZONE_COL = [0, 0, 11, 12, 10]
POL_COL = [0, 22, 5, 4, 20, 2]
SPEED_TEXT = ["||", ">", ">>", ">>>"]
CAR_COL = [8, 12, 10, 7]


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


# ---------------- the land ----------------
def plan_land():
    global river, lakes, woods
    river = []
    left = random.random() < 0.5
    rx = random.randint(3, 6) if left else random.randint(W - 7, W - 4)
    for y in range(H):
        rx = clamp(rx + random.randint(-1, 1), 2 if left else W - 9, 8 if left else W - 3)
        river.append(rx)
    lakes = []
    for k in range(2):
        lakes.append([random.randint(12, W - 13), 2 if k == 0 else H - 3, random.randint(3, 6)])
    woods = []
    for k in range(7):
        woods.append([random.randint(2, W - 3), random.randint(2, H - 3), random.randint(2, 4)])


def make_rows(y0, y1):
    for y in range(y0, y1):
        for x in range(W):
            t = 0
            if abs(x - river[y]) <= 1 or (abs(x - river[y]) == 2 and (x + y) % 3 == 0):
                t = 1
            for b in lakes:
                if (x - b[0]) ** 2 + ((y - b[1]) * 2) ** 2 < b[2] * 3:
                    t = 1
            if t == 0:
                for b in woods:
                    if (x - b[0]) ** 2 + (y - b[1]) ** 2 <= b[2] * b[2] and random.random() < 0.8:
                        t = 2
            ter.append(t)


# ---------------- a new game, saving and loading ----------------
def reset_grids():
    global kind, lvl, pwr, wat, lv, pol, cfire, cpol, csch, ccli, cpark, cstad
    kind = blank(0)
    lvl = blank(0)
    pwr = blank(0)
    wat = blank(0)
    lv = blank(30)
    pol = blank(0)
    cfire = blank(0)
    cpol = blank(0)
    csch = blank(0)
    ccli = blank(0)
    cpark = blank(0)
    cstad = blank(0)


def reset_city():
    global money, month, tax, tier, debt, pop, cjobs, ijobs, happy, traffic, dem, income, upkeep, net, fires
    global phase, scan, speed, cur_x, cur_y, best_pop_seen, polluted
    money = 10000
    month = 0
    tax = 8
    tier = 0
    debt = 0
    pop = 0
    cjobs = 0
    ijobs = 0
    happy = 50
    traffic = 0
    polluted = 0
    dem = [60, 30, 50]
    income = 0
    upkeep = 0
    net = 0
    fires = []
    phase = 0
    scan = 0
    speed = 1
    cur_x = W // 2
    cur_y = H // 2
    best_pop_seen = 0
    reset_acc()


def new_game():
    global state, gen, ter
    for i in range(tick % 997):   # the KITE starts its dice the same way each time: stir by the wait on the title
        random.random()
    ter = []
    reset_grids()
    reset_city()
    plan_land()
    gen = 0
    state = "making"


def make_world():
    global gen, state
    make_rows(gen * 8, gen * 8 + 8)
    gen += 1
    if gen * 8 >= H:
        state = "play"
        say("welcome", "")
        save_game()


def save_game():
    save("city", {"ter": ter, "kind": kind, "lvl": lvl, "money": money, "month": month, "tax": tax, "tier": tier,
                  "debt": debt, "pop": pop, "cjobs": cjobs, "ijobs": ijobs, "happy": happy, "dem": dem})


def load_game():
    global ter, kind, lvl, money, month, tax, tier, debt, pop, cjobs, ijobs, happy, dem, state
    d = load("city", None)
    reset_grids()
    reset_city()
    ter = d["ter"]
    kind = d["kind"]
    lvl = d["lvl"]
    money = d["money"]
    month = d["month"]
    tax = d["tax"]
    tier = d["tier"]
    debt = d["debt"]
    pop = d["pop"]
    cjobs = d["cjobs"]
    ijobs = d["ijobs"]
    happy = d["happy"]
    dem = d["dem"]
    state = "play"


# ---------------- building ----------------
def unlocked(t):
    return best_pop_seen >= NEED[t]


def place(t, x, y, quiet):
    # build tool t at (x, y); returns True when something was built
    global money
    if not inside(x, y):
        return False
    i = idx(x, y)
    if ter[i] == 1:
        if not quiet:
            say("on_water", "")
            sfx(90, 0.12, "square")
        return False
    if is_burning(i):
        return False
    if t == 0:
        if kind[i] == EMPTY and ter[i] != 2:
            return False
        if money < COST[0]:
            say("no_money", "")
            return False
        money -= COST[0]
        kind[i] = EMPTY
        lvl[i] = 0
        ter[i] = 0
        dust(x, y, 5)
        sfx(140, 0.1, "noise")
        changed()
        return True
    if kind[i] != EMPTY:
        if not quiet and kind[i] != t:
            say("occupied", "")
            sfx(90, 0.12, "square")
        return False
    if not unlocked(t):
        if not quiet:
            say("locked", " " + str(NEED[t]))
            sfx(90, 0.12, "square")
        return False
    cost = COST[t] + (5 if ter[i] == 2 else 0)
    if money < cost:
        if not quiet:
            say("no_money", "")
            sfx(90, 0.12, "square")
        return False
    money -= cost
    ter[i] = 0
    kind[i] = t
    lvl[i] = 0
    dust(x, y, 8 if t >= PLANT else 3)
    if t >= PLANT and t != LINE:
        shake_it(4)
        sfx(220, 0.15, "square")
    else:
        sfx(520 + t * 30, 0.05, "triangle")
    changed()
    return True


def changed():
    global phase, scan
    # power, water and services are worked out again before the next tiles are looked at
    if phase >= 3:
        phase = 0


def is_burning(i):
    for f in fires:
        if f[0] == i:
            return True
    return False


# ---------------- the simulation (spread over the frames) ----------------
def compute_power():
    global pwr, power_short
    pwr = blank(0)
    q = []
    for i in range(W * H):
        if kind[i] == PLANT:
            pwr[i] = 1
            q.append(i)
    cap = len(q) * PLANT_CAP
    used = 0
    power_short = False
    head = 0
    while head < len(q):
        i = q[head]
        head += 1
        x = i % W
        y = i // W
        for d in DIRS:
            nx = x + d[0]
            ny = y + d[1]
            if inside(nx, ny):
                j = idx(nx, ny)
                k = kind[j]
                if pwr[j] == 0 and k != EMPTY and k != RUBBLE:
                    if k != ROAD and k != LINE:
                        if used >= cap:
                            power_short = True
                            continue
                        used += 1
                    pwr[j] = 1
                    q.append(j)


DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1]]


def stamp(grid, cx, cy, r, amount):
    for y in range(max(0, cy - r), min(H, cy + r + 1)):
        for x in range(max(0, cx - r), min(W, cx + r + 1)):
            if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r + 1:
                grid[idx(x, y)] += amount


def compute_cover():
    global wat, cfire, cpol, csch, ccli, cpark, cstad
    wat = blank(0)
    cfire = blank(0)
    cpol = blank(0)
    csch = blank(0)
    ccli = blank(0)
    cpark = blank(0)
    cstad = blank(0)
    for i in range(W * H):
        k = kind[i]
        if k >= TOWER and k <= STADIUM and (pwr[i] == 1 or k == PARK):
            g = None
            if k == TOWER:
                g = wat
            elif k == PARK:
                g = cpark
            elif k == SCHOOL:
                g = csch
            elif k == CLINIC:
                g = ccli
            elif k == FIRE:
                g = cfire
            elif k == POLICE:
                g = cpol
            elif k == STADIUM:
                g = cstad
            stamp(g, i % W, i // W, RADIUS[k], 1)


def compute_pollution():
    global pol
    pol = blank(0)
    for i in range(W * H):
        k = kind[i]
        if k == PLANT:
            stamp(pol, i % W, i // W, 3, 2)
        elif k == IND and lvl[i] > 0:
            stamp(pol, i % W, i // W, 2 + lvl[i] // 2, 1)


def reset_acc():
    global acc_res, acc_com, acc_ind, hsum, hn, roads, polsum
    acc_res = 0
    acc_com = 0
    acc_ind = 0
    hsum = 0
    hn = 0
    roads = 0
    polsum = 0


def has_road(x, y):
    for d in DIRS:
        nx = x + d[0]
        ny = y + d[1]
        if inside(nx, ny) and kind[idx(nx, ny)] == ROAD:
            return True
    return False


def near_water(x, y):
    for d in DIRS:
        nx = x + d[0]
        ny = y + d[1]
        if inside(nx, ny) and ter[idx(nx, ny)] == 1:
            return True
    return False


def happy_at(i):
    h = 52 + csch[i] * 8 + ccli[i] * 8 + cpol[i] * 5 + min(2, cpark[i]) * 6 + cstad[i] * 10 + (lv[i] - 40) // 4
    h -= pol[i] * 6 + (tax - 7) * 3 + max(0, traffic - 70) // 3
    if cpol[i] == 0 and lvl[i] >= 2 and pop >= TOWN:
        h -= 8     # crime where no police come
    return clamp(h, 0, 100)


def sim_tile(i):
    global acc_res, acc_com, acc_ind, hsum, hn, roads, polsum
    k = kind[i]
    x = i % W
    y = i // W
    v = 34 + min(2, cpark[i]) * 10 + csch[i] * 6 + ccli[i] * 6 + cpol[i] * 4 + cstad[i] * 8 - pol[i] * 7
    if near_water(x, y):
        v += 10
    lv[i] = clamp(v, 0, 100)
    if k == ROAD:
        roads += 1
        return
    if k != RES and k != COM and k != IND:
        return
    l = lvl[i]
    if not is_burning(i):
        ok = pwr[i] == 1 and has_road(x, y)
        top = 3 if wat[i] == 1 else 1
        if k == RES and lv[i] < 30:
            top = min(top, 2)
        good = True
        if k == RES:
            h = happy_at(i)
            hsum += h * max(1, l)
            hn += max(1, l)
            good = h >= 25 or l == 0
            polsum += pol[i]
        d = dem[k - 2]
        if ok and good and l < top and d > 0 and random.random() < 0.15 + d / 250 + (lv[i] - 40) / 300:
            l += 1
            if on_screen(x, y):
                dust(x, y, 4)
        elif l > 0 and (not ok or l > top or d < -40 or not good) and random.random() < 0.3:
            l -= 1
        lvl[i] = l
    if k == RES:
        acc_res += CAP[k][l]
    elif k == COM:
        acc_com += CAP[k][l]
    else:
        acc_ind += CAP[k][l]


def simulate():
    global phase, scan
    if speed == 0:
        return
    if phase == 0:
        compute_power()
        phase = 1
        return
    if phase == 1:
        compute_cover()
        phase = 2
        return
    if phase == 2:
        compute_pollution()
        phase = 3
        return
    n = SPEEDS[speed]
    while n > 0 and scan < W * H:
        sim_tile(scan)
        scan += 1
        n -= 1
    if scan >= W * H:
        scan = 0
        end_month()
        phase = 0


def end_month():
    global month, pop, cjobs, ijobs, happy, traffic, dem, income, upkeep, net, money, tier, debt, best_pop_seen
    global polluted
    month += 1
    pop = acc_res
    cjobs = acc_com
    ijobs = acc_ind
    happy = hsum // hn if hn > 0 else 50
    polluted = polsum
    traffic = clamp((pop + cjobs + ijobs) * 100 // max(1, roads * 30), 0, 150)
    jobs = cjobs + ijobs
    r = (jobs * 1.25 + 120 - pop) / (60 + pop * 0.2) + (happy - 50) / 100
    c = (pop * 0.4 + 15 - cjobs) / (30 + pop * 0.1)
    n = (pop * 0.5 + 40 - ijobs) / (30 + pop * 0.1)
    t = (tax - 7) * 0.06
    dem = [int(clamp(r - t, -1, 1) * 100), int(clamp(c - t, -1, 1) * 100), int(clamp(n - t, -1, 1) * 100)]
    income = (pop * tax) // 40 + (jobs * tax) // 80
    upkeep = roads // 6
    for i in range(W * H):
        upkeep += UPKEEP[kind[i]]
    net = income - upkeep
    money += net
    if pop > best_pop_seen:
        best_pop_seen = pop
    if tier == 0 and pop >= TOWN:
        tier = 1
        say("now_town", "")
        fanfare()
    elif tier == 1 and pop >= CITY:
        tier = 2
        say("now_city", "")
        fanfare()
    if pop > load("best", 0):
        save("best", pop)
    floaters.append([3, MAP_Y + 1, ("+" if net >= 0 else "") + str(net), 11 if net >= 0 else 8, 60])
    if money < 0:
        debt += 1
        say("in_debt", " " + str(6 - debt))
        sfx(110, 0.3, "square")
        if debt >= 6:
            finish("lost")
            return
    else:
        debt = 0
    events()
    if pop >= WIN_POP and money > 0 and net >= 0:
        finish("won")
        return
    reset_acc()
    save_game()


def events():
    global money
    if pop >= 120 and random.random() < 0.15 + pop / 8000:
        start_fire()
    elif cjobs > 120 and random.random() < 0.08:
        gift = 150 + cjobs // 2
        money += gift
        say("fair", " +$" + str(gift))
        sfx(880, 0.1, "triangle")


def start_fire():
    picks = []
    for i in range(W * H):
        k = kind[i]
        if (k >= RES and k <= IND and lvl[i] > 0) or (k >= PLANT and k <= STADIUM and k != LINE and k != PARK):
            picks.append(i)
    if len(picks) == 0 or len(fires) >= 30:
        return
    i = random.choice(picks)
    if not is_burning(i):
        fires.append([i, 420, False, 0])
        say("fire", "")
        sfx(160, 0.4, "noise")
        shake_it(6)


def burn():
    # fires burn down what they stand on unless a fire station covers it; the fire truck puts them out
    global fires
    if speed == 0:
        return
    keep = []
    for f in fires:
        i = f[0]
        f[1] -= speed
        f[3] += speed
        if cfire[i] > 0 and not f[2]:
            f[2] = True
            f[1] = min(f[1], 150)
        if not f[2] and f[3] >= 120:
            f[3] = 0
            if random.random() < 0.35:
                spread(i)
        if random.random() < 0.3 and on_screen(i % W, i // W):
            parts.append([(i % W) * T + random.randint(3, 12), (i // W) * T + 4, random.random() - 0.5, -0.6, 30, 5])
        if f[1] > 0:
            keep.append(f)
        elif f[2]:
            if lvl[i] > 0:
                lvl[i] -= 1
            say("fire_out", "")
        else:
            kind[i] = RUBBLE
            lvl[i] = 0
            dust(i % W, i // W, 10)
            say("burned", "")
            changed()
    fires = keep


def spread(i):
    x = i % W
    y = i // W
    d = random.choice(DIRS)
    if inside(x + d[0], y + d[1]):
        j = idx(x + d[0], y + d[1])
        k = kind[j]
        if k >= RES and k <= STADIUM and k != LINE and k != PARK and not is_burning(j):
            fires.append([j, 420, False, 0])


def finish(how):
    global state, result, menu
    state = "end"
    result = how
    menu = 0
    if how == "won":
        save("wins", load("wins", 0) + 1)
        fanfare()
    else:
        sfx(80, 0.8, "saw")
    save("city", None)


# ---------------- juice ----------------
def dust(x, y, n):
    for k in range(n):
        if len(parts) < 80:
            parts.append([x * T + 8, y * T + 8, random.random() * 2 - 1, random.random() * -1.5, 20 + random.randint(0, 15),
                          random.choice([6, 7, 15])])


def shake_it(n):
    global shake
    shake = max(shake, n)


def fanfare():
    sfx(523, 0.12, "square")
    sfx(659, 0.12, "square")
    sfx(784, 0.25, "square")
    shake_it(3)


def say(key, extra):
    global message, message_t
    message = tr(key) + extra
    message_t = 150


# ---------------- your input ----------------
state = "title"
tick = 0
menu = 0
gen = 0
ter = []
river = []
lakes = []
woods = []
fires = []
parts = []
floaters = []
power_short = False
tool = 1
tool_pick = 1
overlay = 0
cam_x = 0
cam_y = 0
rep = 0
shake = 0
message = ""
message_t = 0
result = ""
last_mx = -1
last_my = -1
last_paint = -1
reset_grids()
reset_city()
has_save = load("city", None) is not None


def arrows():
    global rep
    if btn(LEFT) or btn(RIGHT) or btn(UP) or btn(DOWN):
        rep += 1
    else:
        rep = 0
    if rep != 1 and not (rep > 14 and rep % 3 == 0):
        return [0, 0]
    dx = (1 if btn(RIGHT) else 0) - (1 if btn(LEFT) else 0)
    dy = (1 if btn(DOWN) else 0) - (1 if btn(UP) else 0)
    return [dx, dy]


def follow():
    global cam_x, cam_y
    if cur_x < cam_x + 1:
        cam_x = cur_x - 1
    if cur_x > cam_x + VW - 2:
        cam_x = cur_x - VW + 2
    if cur_y < cam_y + 1:
        cam_y = cur_y - 1
    if cur_y > cam_y + VH - 2:
        cam_y = cur_y - VH + 2
    cam_x = clamp(cam_x, 0, W - VW)
    cam_y = clamp(cam_y, 0, H - VH)


def play_input():
    global cur_x, cur_y, state, overlay, speed, tool_pick, last_mx, last_my, last_paint, menu
    mx = mouse_x()
    my = mouse_y()
    moved = False
    if mx != last_mx or my != last_my:
        last_mx = mx
        last_my = my
        if MAP_Y <= my < MAP_Y + VH * T:
            cur_x = clamp(cam_x + mx // T, 0, W - 1)
            cur_y = clamp(cam_y + (my - MAP_Y) // T, 0, H - 1)
    if mouse_btnp(0):
        if my < MAP_Y:
            if mx < 90:
                state = "budget"
            elif mx >= 200:
                speed = (speed + 1) % 4
            return
        if my >= MAP_Y + VH * T:
            if mx < 160:
                open_tools()
            elif mx < 250:
                overlay = (overlay + 1) % len(OVERLAYS)
            return
    a = arrows()
    if a[0] != 0 or a[1] != 0:
        cur_x = clamp(cur_x + a[0], 0, W - 1)
        cur_y = clamp(cur_y + a[1], 0, H - 1)
        moved = True
        follow()
    if mouse_btn(0) and MAP_Y <= my < MAP_Y + VH * T:
        i = idx(cur_x, cur_y)
        if i != last_paint or mouse_btnp(0):
            place(tool, cur_x, cur_y, not mouse_btnp(0))
            last_paint = i
    else:
        last_paint = -1
    if btnp(A) or (btn(A) and moved):
        place(tool, cur_x, cur_y, not btnp(A))
    if btnp(B):
        open_tools()
    if btnp(C):
        overlay = (overlay + 1) % len(OVERLAYS)
        sfx(660, 0.04, "triangle")
    if btnp(D):
        speed = (speed + 1) % 4
        sfx(440 + speed * 110, 0.05, "triangle")
    if btnp(START):
        state = "budget"
        sfx(660, 0.04, "triangle")
    edge_scroll(mx, my)


def edge_scroll(mx, my):
    # the mouse at the edge of the map moves the view
    global cam_x, cam_y
    if tick % 6 != 0 or mx < 0 or my < MAP_Y or my >= MAP_Y + VH * T or (mx == 0 and my == 0):
        return
    if mx < 4:
        cam_x = max(0, cam_x - 1)
    elif mx > 315:
        cam_x = min(W - VW, cam_x + 1)
    if my < MAP_Y + 4:
        cam_y = max(0, cam_y - 1)
    elif my > MAP_Y + VH * T - 5:
        cam_y = min(H - VH, cam_y + 1)


def open_tools():
    global state, tool_pick
    state = "tools"
    tool_pick = tool
    sfx(660, 0.04, "triangle")


def tools_input():
    global state, tool, tool_pick
    if btnp(UP):
        tool_pick = (tool_pick - 1) % len(TOOLS)
    if btnp(DOWN):
        tool_pick = (tool_pick + 1) % len(TOOLS)
    if btnp(LEFT) or btnp(RIGHT):
        tool_pick = (tool_pick + 7) % len(TOOLS)
    pick = btnp(A)
    if mouse_btnp(0):
        mx = mouse_x()
        my = mouse_y()
        row = (my - 30) // 17
        col = 0 if mx < 160 else 1
        if 0 <= row < 7 and 20 <= mx < 300:
            tool_pick = col * 7 + row
            pick = True
    if pick:
        if unlocked(tool_pick):
            tool = tool_pick
            state = "play"
            sfx(780, 0.05, "triangle")
        else:
            sfx(90, 0.12, "square")
    if btnp(B) or btnp(START):
        state = "play"


def budget_input():
    global state, tax
    change = 0
    if btnp(LEFT):
        change = -1
    if btnp(RIGHT):
        change = 1
    if mouse_btnp(0):
        mx = mouse_x()
        my = mouse_y()
        if 40 <= my < 56:
            change = -1 if mx < 160 else 1
        else:
            state = "play"
    if change != 0:
        tax = clamp(tax + change, 0, 20)
        sfx(500 + tax * 20, 0.04, "triangle")
    if btnp(A) or btnp(B) or btnp(START):
        state = "play"


def update():
    global tick, state, menu, message_t, shake, has_save, cam_x, cam_y
    tick += 1
    if message_t > 0:
        message_t -= 1
    if shake > 0:
        shake -= 1
    age_juice()
    if state == "title":
        n = 2 if has_save else 1
        if btnp(UP) or btnp(DOWN):
            menu = (menu + 1) % n
        click = mouse_btnp(0) and 90 <= mouse_y() < 116
        if click:
            menu = 0 if mouse_y() < 103 or not has_save else 1
        if btnp(A) or btnp(START) or click:
            if has_save and menu == 0:
                load_game()
            else:
                new_game()
            cam_x = clamp(cur_x - VW // 2, 0, W - VW)
            cam_y = clamp(cur_y - VH // 2, 0, H - VH)
        return
    if state == "making":
        make_world()
        return
    if state == "end":
        if btnp(A) or btnp(START) or mouse_btnp(0):
            state = "title"
            menu = 0
            has_save = load("city", None) is not None
        return
    if state == "tools":
        tools_input()
        return
    if state == "budget":
        budget_input()
        return
    play_input()
    simulate()
    burn()


def age_juice():
    global parts, floaters
    keep = []
    for p in parts:
        p[0] += p[2]
        p[1] += p[3]
        p[4] -= 1
        if p[4] > 0:
            keep.append(p)
    parts = keep
    keep = []
    for f in floaters:
        f[1] += 0.25
        f[4] -= 1
        if f[4] > 0:
            keep.append(f)
    floaters = keep


# ---------------- drawing ----------------
def on_screen(x, y):
    return cam_x <= x < cam_x + VW and cam_y <= y < cam_y + VH


def road_sprite(x, y):
    h = (x > 0 and kind[idx(x - 1, y)] == ROAD) or (x < W - 1 and kind[idx(x + 1, y)] == ROAD)
    v = (y > 0 and kind[idx(x, y - 1)] == ROAD) or (y < H - 1 and kind[idx(x, y + 1)] == ROAD)
    if h and v:
        return 6
    if v:
        return 5
    return 4


def draw_map():
    ox = 0
    oy = MAP_Y
    if shake > 0:
        ox = random.randint(-2, 2)
        oy = MAP_Y + random.randint(-2, 2)
    blink = (tick // 20) % 2 == 0
    for y in range(VH):
        for x in range(VW):
            wx = cam_x + x
            wy = cam_y + y
            i = idx(wx, wy)
            sx = ox + x * T
            sy = oy + y * T
            t = ter[i]
            if t == 1:
                spr(1 if (wx + wy + tick // 30) % 2 == 0 else 3, sx, sy)
            else:
                spr(0, sx, sy)
                if t == 2:
                    spr(2, sx, sy)
            k = kind[i]
            if k == ROAD:
                r = road_sprite(wx, wy)
                spr(r, sx, sy)
                if (wx * 7 + wy * 13) % 100 < traffic:   # more traffic, more cars
                    drive(r, sx, sy, wx * 5 + wy * 3)
            elif k >= RES and k <= IND:
                spr(8 + (k - 2) * 4 + lvl[i], sx, sy)
                if lvl[i] > 0 and pwr[i] == 0 and blink:
                    spr(34, sx, sy)
            elif k != EMPTY:
                spr(ICON[k], sx, sy)
    for f in fires:
        fx = f[0] % W
        fy = f[0] // W
        if on_screen(fx, fy):
            sx = ox + (fx - cam_x) * T
            sy = oy + (fy - cam_y) * T
            spr(29 + (tick // 8) % 2, sx, sy)
            if f[2]:
                spr(32, sx + (8 if (tick // 10) % 2 == 0 else 6), sy + 6)
    if overlay > 0:
        draw_overlay(ox, oy)
    for p in parts:
        pset(int(p[0]) - cam_x * T + ox, int(p[1]) - cam_y * T + oy, p[5])
    c = 10 if blink else 7
    rect(ox + (cur_x - cam_x) * T, oy + (cur_y - cam_y) * T, T, T, c)
    if tool >= PLANT and tool != LINE and RADIUS[tool] > 0:
        r = RADIUS[tool] * T
        circ(ox + (cur_x - cam_x) * T + 8, oy + (cur_y - cam_y) * T + 8, r, 13)


def drive(r, sx, sy, seed):
    # a little car going along the road (horizontal roads: across, vertical: down)
    p = (tick // 2 + seed * 3) % 16
    col = CAR_COL[seed % 4]
    if r == 5:
        rectfill(sx + 4, sy + p, 3, 4, col)
    else:
        rectfill(sx + p, sy + 4, 4, 3, col)


def draw_overlay(ox, oy):
    for y in range(VH):
        for x in range(VW):
            i = idx(cam_x + x, cam_y + y)
            sx = ox + x * T
            sy = oy + y * T
            if overlay == 1:
                if kind[i] != EMPTY and kind[i] != ROAD:
                    rectfill(sx + 5, sy + 5, 6, 6, 10 if pwr[i] == 1 else 8)
            elif overlay == 2:
                if wat[i] > 0:
                    rectfill(sx + 5, sy + 5, 6, 6, 12)
            elif overlay == 3:
                if ter[i] != 1:
                    rectfill(sx + 4, sy + 4, 8, 8, VALUE_COL[lv[i] // 20])
            elif pol[i] > 0:
                rectfill(sx + 4, sy + 4, 8, 8, POL_COL[min(5, pol[i])])


def money_text(v):
    return "$" + str(v)


def draw_top():
    rectfill(0, 0, 320, MAP_Y, 17)
    text(money_text(money), 3, 1, 8 if money < 0 else 10)
    text(tr("pop") + " " + str(pop), 74, 1, 7)
    text(tr("m" + str(month % 12)) + " " + tr("year") + str(month // 12 + 1), 168, 1, 6)
    text(SPEED_TEXT[speed], 232, 1, 11 if speed > 0 else 8)
    face = 11 if happy >= 60 else (10 if happy >= 40 else 8)
    circfill(270, 4, 3, face)
    text(str(happy) + "%", 277, 1, face)
    for f in floaters:
        text(f[2], f[0], int(f[1]), f[3])


def draw_bottom():
    y0 = MAP_Y + VH * T
    rectfill(0, y0, 320, 180 - y0, 17)
    line(0, y0, 319, y0, 13)
    spr(ICON[tool], 2, y0 + 3)
    text(tr(TOOLS[tool]), 22, y0 + 3, 7)
    text(money_text(COST[tool]), 22, y0 + 14, 10)
    text(tr(OVERLAYS[overlay]), 160, y0 + 3, 13 if overlay == 0 else 12)
    text(tile_info(), 160, y0 + 14, 6)
    names = ["R", "C", "I"]
    for k in range(3):
        bx = 268 + k * 17
        h = dem[k] * 9 // 100
        rectfill(bx, y0 + 12 - max(0, h), 8, abs(h) + 1, ZONE_COL[k + 2] if h >= 0 else 8)
        text(names[k], bx, y0 + 15, ZONE_COL[k + 2])
    if message_t > 0:
        w = text(message, 0, -20, 0)
        rectfill(160 - w // 2 - 3, MAP_Y + 2, w + 6, 11, 0)
        text(message, 160 - w // 2, MAP_Y + 4, 10)


def tile_info():
    i = idx(cur_x, cur_y)
    k = kind[i]
    if k >= RES and k <= IND:
        s = tr("lvl") + str(lvl[i])
        if pwr[i] == 0:
            s = s + " " + tr("no_power")
        elif wat[i] == 0:
            s = s + " " + tr("no_water")
        elif not has_road(cur_x, cur_y):
            s = s + " " + tr("no_road")
        return s
    if ter[i] == 1:
        return tr("water")
    return tr("value") + " " + str(lv[i])


def panel(title):
    rectfill(14, 12, 292, 156, 17)
    rect(14, 12, 292, 156, 13)
    text(title, 24, 18, 10)


def draw_tools():
    panel(tr("pick_tool"))
    for t in range(len(TOOLS)):
        col = t // 7
        row = t % 7
        x = 24 + col * 140
        y = 30 + row * 17
        if t == tool_pick:
            rectfill(x - 4, y - 1, 136, 17, 1)
        spr(ICON[t], x, y)
        ok = unlocked(t)
        text(tr(TOOLS[t]), x + 20, y + 1, 7 if ok else 5)
        if ok:
            text(money_text(COST[t]), x + 20, y + 9, 10)
        else:
            text(tr("needs") + " " + str(NEED[t]), x + 20, y + 9, 8)
    text(tr("tool_keys"), 24, 154, 13)


def draw_budget():
    panel(tr("budget"))
    text(tr("tax") + " " + str(tax) + "%", 24, 32, 7)
    rectfill(24, 44, 202, 6, 1)
    rectfill(24, 44, tax * 10 + 2, 6, 9)
    text("<", 230, 43, 10)
    text(">", 244, 43, 10)
    text(tr("income") + " " + money_text(income), 24, 60, 11)
    text(tr("upkeep") + " " + money_text(upkeep), 24, 72, 8)
    text(tr("net") + " " + money_text(net), 24, 84, 11 if net >= 0 else 8)
    text(tr("jobs") + " " + str(cjobs + ijobs), 168, 60, 7)
    text(tr("traffic") + " " + str(traffic) + "%", 168, 72, 7)
    text(tr("ov_pollution") + " " + str(polluted), 168, 96, 7)
    text(tr("happy") + " " + str(happy) + "%", 168, 84, 7)
    text(tr("demand") + "  R " + str(dem[0]) + "  C " + str(dem[1]) + "  I " + str(dem[2]), 24, 108, 6)
    text(tr("rank" + str(tier)), 24, 120, 10)
    nxt = TOWN if tier == 0 else (CITY if tier == 1 else WIN_POP)
    text(tr("next") + " " + str(nxt) + " " + tr("citizens"), 24, 132, 6)
    if power_short:
        text(tr("power_short"), 24, 144, 8)
    text(tr("budget_keys"), 24, 154, 13)


def draw_title():
    cls(1)
    for k in range(20):
        h = 20 + (k * 37) % 30
        rectfill(k * 16, 120 - h, 15, h, 17)
        for wy in range(120 - h + 4, 118, 6):
            if (k * 7 + wy) % 3 != 0:
                pset(k * 16 + 4, wy, 10)
                pset(k * 16 + 10, wy, 10)
    rectfill(0, 120, 320, 60, 17)
    spr(11, 40, 30)
    spr(15, 264, 30)
    w = text(tr("title"), 0, -20, 0)
    text(tr("title"), 160 - w // 2 + 1, 33, 0)
    text(tr("title"), 160 - w // 2, 32, 10)
    w = text(tr("tagline"), 0, -20, 0)
    text(tr("tagline"), 160 - w // 2, 48, 7)
    if has_save:
        text(("> " if menu == 0 else "  ") + tr("continue"), 110, 92, 7 if menu == 0 else 6)
        text(("> " if menu == 1 else "  ") + tr("new_game"), 110, 104, 7 if menu == 1 else 6)
    else:
        text("> " + tr("new_game"), 110, 98, 7)
    text(tr("keys1"), 20, 128, 13)
    text(tr("keys2"), 20, 138, 13)
    text(tr("best") + " " + str(load("best", 0)) + "   " + tr("wins") + " " + str(load("wins", 0)), 20, 156, 6)


def draw_end():
    cls(1)
    won = result == "won"
    text(tr("end_" + result), 24, 40, 10 if won else 8)
    text(tr("pop") + " " + str(pop), 24, 64, 7)
    text(tr("happy") + " " + str(happy) + "%", 24, 76, 7)
    text(money_text(money), 24, 88, 10)
    text(tr("months") + " " + str(month), 24, 100, 7)
    text(tr("best") + " " + str(load("best", 0)), 24, 112, 6)
    text(tr("press"), 24, 140, 13)
    if won:
        for k in range(12):
            c = [8, 9, 10, 11, 12, 14][(k + tick // 6) % 6]
            circfill(200 + (k * 23) % 100, 60 + (k * 37 + tick) % 80, 2, c)


def draw():
    cls(0)
    if state == "title":
        draw_title()
        return
    if state == "making":
        cls(1)
        text(tr("making"), 100, 86, 7)
        return
    if state == "end":
        draw_end()
        return
    draw_map()
    draw_top()
    draw_bottom()
    if state == "tools":
        draw_tools()
    elif state == "budget":
        draw_budget()
