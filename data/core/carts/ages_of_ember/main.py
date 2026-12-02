# Ages of Ember - a 4X strategy game for the KITE-32, written in KITE Python.
# Explore a new continent, found cities, research, build and fight. Two rival peoples
# want the land too. Win by taking every rival city, or by raising the Ember Spire.
#
# Arrows: move the unit (or the cursor).  A: found a city / fortify / open a city.
# B: skip this unit.  C: look around (cursor) or back to your units.  D: end the turn.
# START: research.  Mouse: click a unit or city to pick it, click next to a unit to move.
import math
import random

W = 40
H = 26
T = 16
VW = 20
VH = 10
LAST_TURN = 250
AI_ARMY = 24

# ---------------- rules ----------------
# terrain: ocean, coast, grass, plains, forest, hills, mountain, desert
FOOD = [1, 1, 2, 1, 1, 0, 0, 0]
PROD = [0, 0, 0, 1, 2, 2, 1, 1]
COST = [99, 99, 1, 1, 2, 2, 99, 1]
COVER = [0, 0, 0, 0, 50, 50, 0, 0]
TERRAIN = ["ocean", "coast", "grass", "plains", "forest", "hills", "mountain", "desert"]

UNITS = ["settler", "warrior", "archer", "horseman", "swordsman", "knight"]
U_COST = [30, 10, 18, 24, 30, 42]
U_ATT = [0, 2, 2, 3, 5, 7]
U_DEF = [1, 2, 4, 2, 4, 5]
U_MOVES = [1, 1, 1, 2, 1, 2]
U_TECH = [-1, -1, 1, 4, 5, 6]

BUILDINGS = ["granary", "workshop", "walls", "library", "spire"]
B_COST = [30, 40, 30, 40, 220]
B_TECH = [0, 3, 3, 2, 7]

TECHS = ["pottery", "archery", "writing", "masonry", "riding", "iron", "chivalry", "ember_lore"]
TECH_COST = [12, 18, 24, 30, 36, 48, 60, 90]
AI_TECHS = [1, 0, 3, 4, 2, 5, 6, 7]

CIV_COLOUR = [12, 8, 11]
CITY_NAMES = [["Emberfall", "Ashford", "Brightwater", "Kindlewood", "Glowmere", "Cinderhill", "Sparkhaven", "Hearthton"],
              ["Redcrag", "Bloodmoor", "Scarlet Keep", "Rustvale", "Garnet Bay", "Crimsonholt", "Ironmouth", "Brandmark"],
              ["Jadeport", "Mossgarden", "Verdant", "Willowmere", "Greenhallow", "Fernlea", "Emerald Rock", "Ivyhold"]]


def idx(x, y):
    return y * W + x


def inside(x, y):
    return 0 <= x < W and 0 <= y < H


def land(x, y):
    return inside(x, y) and COST[ter[idx(x, y)]] < 99


# ---------------- the map ----------------
def blobs(n, r0, r1):
    out = []
    for i in range(n):
        out.append([random.randint(6, W - 7), random.randint(5, H - 6), random.randint(r0, r1)])
    return out


def field(bl, x, y):
    v = 0.0
    for b in bl:
        d = math.sqrt((x - b[0]) ** 2 + ((y - b[1]) * 1.3) ** 2)
        if d < b[2]:
            v += 1 - d / b[2]
    return v


def make_rows(y0, y1):
    # the land in rows y0..y1-1 (the world is made over a few frames to stay inside the time budget)
    global hb, mb, ter
    if y0 == 0:
        hb = blobs(16, 3, 8)
        mb = blobs(9, 3, 7)
        ter = []
    for y in range(y0, y1):
        for x in range(W):
            h = field(hb, x, y)
            if h < 0.4 or x < 2 or y < 2 or x > W - 3 or y > H - 3:
                ter.append(0)
                continue
            m = field(mb, x, y) + random.random() * 0.3
            r = random.random()
            if h > 1.5 and r < 0.35:
                ter.append(6)
            elif h > 1.2 and r < 0.4:
                ter.append(5)
            elif m > 0.9:
                ter.append(4)
            elif m < 0.12 and abs(y - H // 2) < 6:
                ter.append(7)
            elif m > 0.45:
                ter.append(2)
            else:
                ter.append(3)


def finish_map():
    keep_biggest_land()
    for y in range(H):
        for x in range(W):
            if ter[idx(x, y)] == 0 and near_land(x, y):
                ter[idx(x, y)] = 1


def near_land(x, y):
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            if inside(x + dx, y + dy) and COST[ter[idx(x + dx, y + dy)]] < 99:
                return True
    return False


def keep_biggest_land():
    # islands and lakes cut off from the main land become sea, so every city can be reached on foot
    region = []
    for i in range(W * H):
        region.append(-1)
    best, best_n, n = -1, 0, 0
    for i in range(W * H):
        if region[i] < 0 and COST[ter[i]] < 99:
            size = len(flood(i % W, i // W, region, n))
            if size > best_n:
                best, best_n = n, size
            n += 1
    for i in range(W * H):
        if COST[ter[i]] < 99 and region[i] != best:
            ter[i] = 0
    return best_n


def flood(sx, sy, mark, tag):
    # breadth-first walk over land from (sx, sy); returns the cells in order, distance in mark
    out = [idx(sx, sy)]
    mark[idx(sx, sy)] = tag
    head = 0
    while head < len(out):
        i = out[head]
        head += 1
        x = i % W
        y = i // W
        for d in DIRS:
            nx = x + d[0]
            ny = y + d[1]
            if land(nx, ny) and mark[idx(nx, ny)] < 0:
                mark[idx(nx, ny)] = tag
                out.append(idx(nx, ny))
    return out


DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]


def site_score(x, y):
    if not land(x, y) or ter[idx(x, y)] == 4 or ter[idx(x, y)] == 5:
        return -1
    s = 0
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            if inside(x + dx, y + dy):
                t = ter[idx(x + dx, y + dy)]
                s += FOOD[t] * 3 + PROD[t] * 2
    return s


def too_close(x, y, d):
    for c in cities:
        if max(abs(c["x"] - x), abs(c["y"] - y)) < d:
            return True
    return False


def pick_start(starts):
    best, best_v = -1, -1
    for i in range(W * H):
        x = i % W
        y = i // W
        sc = site_score(x, y)
        if sc < 8:
            continue
        far = 99
        for s in starts:
            far = min(far, abs(s[0] - x) + abs(s[1] - y))
        v = sc + far * 4
        if v > best_v:
            best, best_v = i, v
    starts.append([best % W, best // W])


# ---------------- the game ----------------
def new_civ():
    known = []
    for i in range(len(TECHS)):
        known.append(False)
    return {"sci": 0, "known": known, "res": -1, "alive": True, "named": 0}


def new_game():
    global units, cities, civs, turn, result, state, gen, tries, starts
    units = []
    cities = []
    civs = [new_civ(), new_civ(), new_civ()]
    turn = 1
    result = ""
    state = "making"
    gen = 0
    tries = 0
    starts = []
    for i in range(tick % 1000):  # the KITE starts its dice the same way each time: stir by the wait on the title
        random.random()


def make_world():
    # one step of making a new world per frame
    global gen, tries
    if gen < 4:
        make_rows(gen * 7, min(H, gen * 7 + 7))
    elif gen == 4:
        finish_map()
        tries += 1
        land_n = 0
        for t in ter:
            if COST[t] < 99:
                land_n += 1
        if land_n < 330 and tries < 8:
            gen = -1     # too little land: again
    elif gen < 8:
        pick_start(starts)
    else:
        begin()
    gen += 1


def begin():
    global seen, cur_x, cur_y
    for c in range(3):
        add_unit(0, c, starts[c][0], starts[c][1])
        add_unit(1, c, starts[c][0], starts[c][1])
    seen = []
    for i in range(W * H):
        seen.append(0)
    cur_x = starts[0][0]
    cur_y = starts[0][1]
    start_turn()


def add_unit(t, owner, x, y):
    u = {"t": t, "o": owner, "x": x, "y": y, "hp": 10, "mv": U_MOVES[t], "fort": False, "done": False, "goal": -1}
    units.append(u)
    return u


def units_at(x, y):
    out = []
    for u in units:
        if u["x"] == x and u["y"] == y:
            out.append(u)
    return out


def city_at(x, y):
    for c in cities:
        if c["x"] == x and c["y"] == y:
            return c
    return None


def found_city(u):
    c = {"name": CITY_NAMES[u["o"]][civs[u["o"]]["named"] % 8], "o": u["o"], "x": u["x"], "y": u["y"], "pop": 1,
         "food": 0, "prod": 0, "build": "warrior", "has": [], "cap": civs[u["o"]]["named"] == 0}
    civs[u["o"]]["named"] += 1
    cities.append(c)
    units.remove(u)
    return c


def can_build(c, item):
    civ = civs[c["o"]]
    if item in UNITS:
        t = UNITS.index(item)
        if t == 0 and c["pop"] < 2:
            return False
        return U_TECH[t] < 0 or civ["known"][U_TECH[t]]
    b = BUILDINGS.index(item)
    if item in c["has"] or not civ["known"][B_TECH[b]]:
        return False
    if item == "spire" and c["o"] != 0:
        return False
    return True


def item_cost(item):
    if item in UNITS:
        return U_COST[UNITS.index(item)]
    return B_COST[BUILDINGS.index(item)]


def options(c):
    out = []
    for item in UNITS:
        if can_build(c, item):
            out.append(item)
    for item in BUILDINGS:
        if can_build(c, item):
            out.append(item)
    return out


def worked(c):
    # the city centre and the best pop tiles around it: [food, prod]
    picks = []
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            x = c["x"] + dx
            y = c["y"] + dy
            if (dx != 0 or dy != 0) and abs(dx) + abs(dy) <= 2 and inside(x, y) and ter[idx(x, y)] != 6:
                picks.append(ter[idx(x, y)])
    food = 2
    prod = 1
    for k in range(min(c["pop"], len(picks))):
        best, best_v = 0, -1
        for i in range(len(picks)):
            v = FOOD[picks[i]] * 3 + PROD[picks[i]] * 2
            if v > best_v:
                best, best_v = i, v
        food += FOOD[picks[best]]
        prod += PROD[picks[best]]
        picks.pop(best)
    if "granary" in c["has"]:
        food += 2
    if "workshop" in c["has"]:
        prod += 2 + prod // 4
    return [food, prod]


def city_sci(c):
    s = 1 + c["pop"]
    if "library" in c["has"]:
        s += 2 + s // 2
    return s


def grow_need(c):
    return 6 + c["pop"] * 3


def grow_city(c):
    yields = worked(c)
    c["food"] += yields[0] - c["pop"] * 2
    if c["food"] >= grow_need(c):
        c["food"] = 0 if "granary" not in c["has"] else grow_need(c) // 3
        c["pop"] += 1
    elif c["food"] < 0:
        c["food"] = 0
        if c["pop"] > 1:
            c["pop"] -= 1
    c["prod"] += yields[1]
    if not can_build(c, c["build"]):
        c["build"] = "warrior"
    cost = item_cost(c["build"])
    if c["prod"] < cost:
        return False
    item = c["build"]
    if item == "settler" and c["pop"] < 2:
        return False
    if item in UNITS and c["o"] != 0 and army_size(c["o"]) >= AI_ARMY:
        return False  # the rivals' armies stop growing here (keeps every turn quick)
    c["prod"] -= cost
    if item in UNITS:
        add_unit(UNITS.index(item), c["o"], c["x"], c["y"])
        if item == "settler":
            c["pop"] -= 1
        if c["o"] == 0:
            note("built", item)
        return True  # the city asks what to build next
    c["has"].append(item)
    if item == "spire":
        win("spire")
    if c["o"] == 0:
        note("built", item)
    return True


def army_size(k):
    n = 0
    for u in units:
        if u["o"] == k:
            n += 1
    return n


def note(key, item):
    global message, message_t
    message = tr(key) + " " + tr(item)
    message_t = 150


def say(key):
    global message, message_t
    message = tr(key)
    message_t = 150


# ---------------- turns ----------------
def end_turn():
    global ai_queue, state, ai_civ
    for c in cities:
        if c["o"] == 0 and grow_city(c):
            orders.append(c)
    research(0)
    for k in range(1, 3):
        if civs[k]["alive"]:
            for c in cities:
                if c["o"] == k:
                    grow_city(c)
                    ai_choose_build(c)
            research(k)
    ai_queue = []
    for u in units:
        if u["o"] != 0:
            ai_queue.append(u)
    if state != "end":   # the Spire may have just been finished
        state = "ai"


def research(k):
    civ = civs[k]
    s = 0
    for c in cities:
        if c["o"] == k:
            s += city_sci(c)
    if civ["res"] < 0:
        if k == 0:
            civ["sci"] += s
            return
        civ["res"] = next_ai_tech(civ)
        if civ["res"] < 0:
            return
    civ["sci"] += s
    if civ["sci"] >= TECH_COST[civ["res"]]:
        civ["sci"] -= TECH_COST[civ["res"]]
        civ["known"][civ["res"]] = True
        if k == 0:
            note("learned", TECHS[civ["res"]])
        civ["res"] = -1


def next_ai_tech(civ):
    for t in AI_TECHS:
        if not civ["known"][t]:
            return t
    return -1


def start_turn():
    global turn, sel, state, menu
    for u in units:
        u["mv"] = U_MOVES[u["t"]]
        u["done"] = u["fort"]
        if u["hp"] < 10:
            u["hp"] = min(10, u["hp"] + (3 if city_at(u["x"], u["y"]) is not None else 1))
    see()
    state = "play"
    if turn >= LAST_TURN:
        win("time")
        return
    if civs[0]["res"] < 0 and len(tech_options()) > 0:
        open_tech()
    sel = next_unit(-1)
    if sel >= 0:
        focus(units[sel])
    save_game()


def next_unit(after):
    n = len(units)
    for k in range(n):
        i = (after + 1 + k) % n
        u = units[i]
        if u["o"] == 0 and u["mv"] > 0 and not u["done"]:
            return i
    return -1


def focus(u):
    global cur_x, cur_y
    cur_x = u["x"]
    cur_y = u["y"]


def see():
    global vis
    vis = []
    for i in range(W * H):
        vis.append(0)
    for u in units:
        if u["o"] == 0:
            reveal(u["x"], u["y"], 2 if ter[idx(u["x"], u["y"])] == 5 else 1)
    for c in cities:
        if c["o"] == 0:
            reveal(c["x"], c["y"], 2)


def reveal(x, y, r):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if inside(x + dx, y + dy):
                vis[idx(x + dx, y + dy)] = 1
                seen[idx(x + dx, y + dy)] = 1


# ---------------- moving and fighting ----------------
def defence(u):
    s = U_DEF[u["t"]] * (1 + COVER[ter[idx(u["x"], u["y"])]] / 100)
    c = city_at(u["x"], u["y"])
    if c is not None:
        s *= 1.5
        if "walls" in c["has"]:
            s *= 2
    if u["fort"]:
        s *= 1.25
    return s * (5 + u["hp"]) / 15


def attack(u):
    return U_ATT[u["t"]] * (5 + u["hp"]) / 15


def best_defender(x, y):
    best, best_v = None, -1
    for d in units_at(x, y):
        if defence(d) > best_v:
            best, best_v = d, defence(d)
    return best


def odds(a, d):
    return attack(a) / (attack(a) + defence(d))


def fight(a, d):
    global boom_x, boom_y, boom_t
    p = odds(a, d)
    while a["hp"] > 0 and d["hp"] > 0:
        if random.random() < p:
            d["hp"] -= random.randint(2, 4)
        else:
            a["hp"] -= random.randint(2, 4)
    boom_x = d["x"]
    boom_y = d["y"]
    boom_t = 20
    if a["hp"] <= 0:
        units.remove(a)
        if d["o"] == 0:
            say("defended")
        return False
    units.remove(d)
    if a["o"] == 0:
        say("won_fight")
    elif d["o"] == 0:
        say("lost_unit")
    return True


def step(u, dx, dy):
    # returns True if the unit did something
    x = u["x"] + dx
    y = u["y"] + dy
    if u["mv"] <= 0 or not land(x, y):
        return False
    u["fort"] = False
    others = units_at(x, y)
    c = city_at(x, y)
    if len(others) > 0 and others[0]["o"] != u["o"]:
        if U_ATT[u["t"]] == 0:
            return False
        d = best_defender(x, y)
        u["mv"] = 0
        if fight(u, d) and len(units_at(x, y)) == 0:
            move_to(u, x, y)
        return True
    if c is not None and c["o"] != u["o"] and U_ATT[u["t"]] == 0:
        return False
    move_to(u, x, y)
    u["mv"] = max(0, u["mv"] - COST[ter[idx(x, y)]])
    return True


def move_to(u, x, y):
    u["x"] = x
    u["y"] = y
    c = city_at(x, y)
    if c is not None and c["o"] != u["o"]:
        capture(c, u)


def capture(c, u):
    loser = c["o"]
    c["o"] = u["o"]
    c["pop"] = max(1, c["pop"] - 1)
    c["build"] = "warrior"
    c["prod"] = 0
    if "walls" in c["has"]:
        c["has"].remove("walls")
    if u["o"] == 0 or loser == 0:
        say("captured" if u["o"] == 0 else "city_lost")
        message_city(c)
    check_alive(loser)


def message_city(c):
    global message
    message = message + " " + c["name"]


def check_alive(k):
    for c in cities:
        if c["o"] == k:
            return
    for u in units:
        if u["o"] == k and u["t"] == 0:
            return
    civs[k]["alive"] = False
    if k == 0:
        win("lost")
    elif not civs[1]["alive"] and not civs[2]["alive"]:
        win("conquest")


def win(how):
    global state, result, final
    if state == "end":
        return
    result = how
    state = "end"
    final = score()
    if how != "lost" and how != "time":
        save("wins", load("wins", 0) + 1)
    if final > load("best", 0):
        save("best", final)
    save("game", None)


def score():
    s = 0
    for c in cities:
        if c["o"] == 0:
            s += 20 + c["pop"] * 5 + len(c["has"]) * 5
    for k in civs[0]["known"]:
        if k:
            s += 10
    if result == "spire" or result == "conquest":
        s += 300 + max(0, LAST_TURN - turn) * 2
    return s


# ---------------- the rival peoples ----------------
def ai_choose_build(c):
    k = c["o"]
    guards = 0
    for u in units_at(c["x"], c["y"]):
        if U_ATT[u["t"]] > 0:
            guards += 1
    mine = 0
    army = 0
    settlers = 0
    for u in units:
        if u["o"] == k:
            if u["t"] == 0:
                settlers += 1
            else:
                army += 1
    for o in cities:
        if o["o"] == k:
            mine += 1
    best_def = "archer" if can_build(c, "archer") else "warrior"
    best_att = "warrior"
    for item in ["horseman", "swordsman", "knight"]:
        if can_build(c, item):
            best_att = item
    if guards == 0:
        c["build"] = best_def
    elif mine + settlers < 3 + turn // 60 and c["pop"] >= 2 and settlers == 0:
        c["build"] = "settler"
    elif army < mine * 2 + turn // 25:
        c["build"] = best_att if turn > 30 else best_def
    else:
        c["build"] = best_att
        for item in ["granary", "walls", "library", "workshop"]:
            if can_build(c, item):
                c["build"] = item
                break


def ai_act(u):
    if u not in units:
        return
    if u["t"] == 0:
        ai_settle(u)
        return
    here = city_at(u["x"], u["y"])
    if here is not None and here["o"] == u["o"]:
        guards = 0
        for o in units_at(u["x"], u["y"]):
            if U_ATT[o["t"]] > 0:
                guards += 1
        if guards <= 1:
            u["fort"] = True
            return
    for k in range(U_MOVES[u["t"]]):
        if u not in units or u["mv"] <= 0:
            return
        # strike a neighbour when the odds are fair
        for d in DIRS:
            x = u["x"] + d[0]
            y = u["y"] + d[1]
            if inside(x, y):
                foe = best_defender(x, y)
                if foe is not None and foe["o"] != u["o"] and (foe["o"] == 0 or turn > 60):
                    if odds(u, foe) > 0.45:
                        step(u, d[0], d[1])
                        return
                c = city_at(x, y)
                if c is not None and c["o"] != u["o"] and foe is None and land(x, y):
                    step(u, d[0], d[1])
                    return
        goal = ai_goal(u)
        if goal < 0:
            u["fort"] = True
            return
        dirn = path_step(u, goal % W, goal // W)
        if dirn is None or not step(u, dirn[0], dirn[1]):
            return


def ai_goal(u):
    k = u["o"]
    army = 0
    for o in units:
        if o["o"] == k and o["t"] > 0:
            army += 1
    attacking = turn > 60 and army >= 6 + turn // 30
    best, best_d = -1, 999
    for c in cities:
        d = abs(c["x"] - u["x"]) + abs(c["y"] - u["y"])
        if attacking and c["o"] == 0 and d < best_d:
            best, best_d = idx(c["x"], c["y"]), d
    if best >= 0:
        return best
    for c in cities:  # otherwise guard the weakest home city
        if c["o"] == k:
            g = len(units_at(c["x"], c["y"]))
            d = abs(c["x"] - u["x"]) + abs(c["y"] - u["y"]) + g * 6
            if d < best_d:
                best, best_d = idx(c["x"], c["y"]), d
    if best == idx(u["x"], u["y"]):
        return -1
    return best


def ai_settle(u):
    if u["goal"] < 0 or too_close(u["goal"] % W, u["goal"] // W, 3):
        u["goal"] = find_site(u)
        if u["goal"] < 0:
            return
    if u["goal"] == idx(u["x"], u["y"]):
        found_city(u)
        return
    dirn = path_step(u, u["goal"] % W, u["goal"] // W)
    if dirn is not None:
        step(u, dirn[0], dirn[1])


def find_site(u):
    mark = blank()
    cells = flood(u["x"], u["y"], mark, 1)
    best, best_v = -1, -1
    for n in range(min(len(cells), 260)):
        i = cells[n]
        x = i % W
        y = i // W
        if too_close(x, y, 3):
            continue
        v = site_score(x, y) * 3 - n // 6
        if v > best_v:
            best, best_v = i, v
    return best


def blank():
    out = []
    for i in range(W * H):
        out.append(-1)
    return out


def path_step(u, gx, gy):
    # first step on a shortest walk from u to (gx, gy) around the land; other units block
    prev = blank()
    goal = idx(gx, gy)
    owner = {}
    for o in units:
        owner[idx(o["x"], o["y"])] = o["o"]
    prev[idx(u["x"], u["y"])] = idx(u["x"], u["y"])
    q = [idx(u["x"], u["y"])]
    head = 0
    while head < len(q) and head < 700:
        i = q[head]
        head += 1
        if i == goal:
            break
        x = i % W
        y = i // W
        for d in DIRS:
            nx = x + d[0]
            ny = y + d[1]
            if land(nx, ny) and prev[idx(nx, ny)] < 0:
                if idx(nx, ny) == goal or owner.get(idx(nx, ny), u["o"]) == u["o"]:
                    prev[idx(nx, ny)] = i
                    q.append(idx(nx, ny))
    if prev[goal] < 0:
        return None
    i = goal
    while prev[i] != idx(u["x"], u["y"]):
        i = prev[i]
    return [i % W - u["x"], i // W - u["y"]]


# ---------------- saving ----------------
def save_game():
    save("game", {"ter": ter, "seen": seen, "units": units, "cities": cities, "civs": civs, "turn": turn})


def load_game():
    global ter, seen, units, cities, civs, turn, result, cur_x, cur_y
    d = load("game", None)
    ter = d["ter"]
    seen = d["seen"]
    units = d["units"]
    cities = d["cities"]
    civs = d["civs"]
    turn = d["turn"]
    result = ""
    cur_x = W // 2
    cur_y = H // 2
    for c in cities:
        if c["o"] == 0:
            cur_x = c["x"]
            cur_y = c["y"]
    start_turn()


# ---------------- your input ----------------
ter = []
seen = []
vis = []
units = []
cities = []
civs = []
orders = []
ai_queue = []
turn = 1
sel = -1
cur_x = 0
cur_y = 0
cam_x = 0
cam_y = 0
state = "title"
tick = 0
gen = 0
tries = 0
starts = []
hb = []
mb = []
menu = 0
message = ""
message_t = 0
result = ""
final = 0
boom_x = 0
boom_y = 0
boom_t = 0
city_open = None
list_items = []
look = False
has_save = load("game", None) is not None


def open_city(c):
    global state, city_open, list_items, menu
    city_open = c
    list_items = options(c)
    menu = 0
    if c["build"] in list_items:
        menu = list_items.index(c["build"])
    state = "city"


def tech_options():
    out = []
    for t in range(len(TECHS)):
        if not civs[0]["known"][t]:
            out.append(t)
    return out


def open_tech():
    global state, list_items, menu
    list_items = tech_options()
    menu = 0
    if civs[0]["res"] in list_items:
        menu = list_items.index(civs[0]["res"])
    state = "tech"


def arrows():
    dx = 0
    dy = 0
    if btnp(LEFT):
        dx = -1
    if btnp(RIGHT):
        dx = 1
    if btnp(UP):
        dy = -1
    if btnp(DOWN):
        dy = 1
    return [dx, dy]


def play_input():
    global sel, cur_x, cur_y, look
    if btnp(D):
        sel = -1
        end_turn()
        return
    if btnp(START):
        open_tech()
        return
    if btnp(C):
        look = not look
        if not look:
            sel = next_unit(sel)
            if sel >= 0:
                focus(units[sel])
        return
    if mouse_btnp(0):
        click(mouse_x() // T + cam_x, mouse_y() // T + cam_y)
        return
    a = arrows()
    if sel >= 0 and not look:
        u = units[sel]
        if a[0] != 0 or a[1] != 0:
            step(u, a[0], a[1])
            after_move(u)
        elif btnp(A):
            if u["t"] == 0:
                if too_close(u["x"], u["y"], 3):
                    say("too_close")
                else:
                    open_city(found_city(u))
                    see()
                    sel = next_unit(-1)
            else:
                u["fort"] = True
                u["done"] = True
                sel = next_unit(sel)
        elif btnp(B):
            u["done"] = True
            sel = next_unit(sel)
        if sel >= 0:
            focus(units[sel])
        return
    cur_x = max(0, min(W - 1, cur_x + a[0]))
    cur_y = max(0, min(H - 1, cur_y + a[1]))
    if btnp(A):
        pick(cur_x, cur_y)


def after_move(u):
    global sel
    see()
    if u not in units:
        sel = next_unit(-1)
    elif u["mv"] <= 0:
        sel = next_unit(units.index(u))


def pick(x, y):
    global sel, look
    c = city_at(x, y)
    if c is not None and c["o"] == 0:
        open_city(c)
        return
    for i in range(len(units)):
        u = units[i]
        if u["x"] == x and u["y"] == y and u["o"] == 0 and u["mv"] > 0:
            u["fort"] = False
            u["done"] = False
            sel = i
            look = False
            return


def click(x, y):
    global cur_x, cur_y
    if sel >= 0 and not look:
        u = units[sel]
        if max(abs(u["x"] - x), abs(u["y"] - y)) == 1:
            step(u, x - u["x"], y - u["y"])
            after_move(u)
            return
    cur_x = max(0, min(W - 1, x))
    cur_y = max(0, min(H - 1, y))
    pick(cur_x, cur_y)


def list_input(n):
    global menu
    if btnp(UP):
        menu = (menu - 1) % n
    if btnp(DOWN):
        menu = (menu + 1) % n
    if mouse_btnp(0):
        row = (mouse_y() - 56) // 11
        if 0 <= row < n:
            menu = row
            return True
    return btnp(A)


def update():
    global state, menu, message_t, boom_t, city_open, turn, tick
    tick += 1
    if message_t > 0:
        message_t -= 1
    if boom_t > 0:
        boom_t -= 1
    if state == "title":
        n = 2 if has_save else 1
        if btnp(UP) or btnp(DOWN):
            menu = (menu + 1) % n
        if btnp(A) or btnp(START):
            if has_save and menu == 0:
                load_game()
            else:
                new_game()
        return
    if state == "making":
        make_world()
        return
    if state == "end":
        if btnp(A) or btnp(START):
            state = "title"
            menu = 0
        return
    if state == "ai":
        # the rivals move one unit per frame, so you can watch them
        if len(ai_queue) > 0:
            ai_act(ai_queue.pop(0))
            if state == "end":
                return
        if len(ai_queue) == 0:
            turn += 1
            start_turn()
        return
    if state == "city":
        if len(list_items) > 0 and list_input(len(list_items)):
            city_open["build"] = list_items[menu]
            state = "play"
        if btnp(B):
            state = "play"
        return
    if state == "tech":
        if len(list_items) == 0 or btnp(B):
            state = "play"
            return
        if list_input(len(list_items)):
            civs[0]["res"] = list_items[menu]
            state = "play"
        return
    if len(orders) > 0:
        open_city(orders.pop(0))
        return
    play_input()


# ---------------- drawing ----------------
def draw_map():
    global cam_x, cam_y
    cam_x = max(0, min(W - VW, cur_x - VW // 2))
    cam_y = max(0, min(H - VH, cur_y - VH // 2))
    for y in range(VH):
        for x in range(VW):
            i = idx(cam_x + x, cam_y + y)
            if seen[i]:
                spr(ter[i], x * T, y * T)
                if not vis[i]:
                    for k in range(0, 16, 2):
                        line(x * T + k, y * T, x * T, y * T + k, 0)
                        line(x * T + 15, y * T + k + 1, x * T + k + 1, y * T + 15, 0)
            else:
                rectfill(x * T, y * T, T, T, 0)
    for c in cities:
        if seen[idx(c["x"], c["y"])] and on_screen(c["x"], c["y"]):
            sx = (c["x"] - cam_x) * T
            sy = (c["y"] - cam_y) * T
            spr(8 + c["o"] * 2 + (1 if c["pop"] >= 4 else 0), sx, sy)
            w = text(str(c["pop"]), 0, -20, 0)
            rectfill(sx, sy, w + 2, 9, CIV_COLOUR[c["o"]])
            text(str(c["pop"]), sx + 1, sy + 1, 0)
            if c["x"] == cur_x and c["y"] == cur_y:   # names only under the cursor: cities sit close together
                w = text(c["name"], 0, -20, 0)
                x0 = max(0, min(318 - w, sx + 8 - w // 2))
                rectfill(x0 - 1, sy - 9, w + 2, 9, 0)
                text(c["name"], x0, sy - 8, CIV_COLOUR[c["o"]])
    for u in units:
        if on_screen(u["x"], u["y"]) and (u["o"] == 0 or vis[idx(u["x"], u["y"])]):
            sx = (u["x"] - cam_x) * T
            sy = (u["y"] - cam_y) * T
            if city_at(u["x"], u["y"]) is None or units_at(u["x"], u["y"])[0] == u:
                spr(16 + u["o"] * 6 + u["t"], sx, sy)
                if u["hp"] < 10:
                    rectfill(sx + 2, sy + 14, 12, 2, 0)
                    rectfill(sx + 2, sy + 14, u["hp"] * 12 // 10, 2, 11 if u["hp"] > 4 else 8)
                if u["fort"]:
                    rect(sx, sy, T, T, 37)
    if boom_t > 0 and on_screen(boom_x, boom_y):
        spr(35, (boom_x - cam_x) * T, (boom_y - cam_y) * T)
    if sel >= 0 and not look:
        u = units[sel]
        if (tick // 15) % 2 == 0:
            rect((u["x"] - cam_x) * T - 1, (u["y"] - cam_y) * T - 1, T + 2, T + 2, 10)
    else:
        rect((cur_x - cam_x) * T, (cur_y - cam_y) * T, T, T, 7 if (tick // 15) % 2 == 0 else 10)


def on_screen(x, y):
    return cam_x <= x < cam_x + VW and cam_y <= y < cam_y + VH


def draw_hud():
    rectfill(0, 160, 320, 20, 17)
    civ = civs[0]
    t = tr("turn") + " " + str(turn)
    if civ["res"] >= 0:
        t = t + "  " + tr(TECHS[civ["res"]]) + " " + str(civ["sci"]) + "/" + str(TECH_COST[civ["res"]])
    elif len(tech_options()) > 0:
        t = t + "  " + tr("no_research")
    else:
        t = t + "  " + tr("all_known")
    text(t, 3, 162, 7)
    if sel >= 0 and not look:
        u = units[sel]
        info = tr(UNITS[u["t"]]) + "  " + tr("hp") + " " + str(u["hp"]) + "  " + tr("moves") + " " + str(u["mv"])
        text(info, 3, 171, 10)
    else:
        i = idx(cur_x, cur_y)
        info = tr(TERRAIN[ter[i]]) if seen[i] else "?"
        c = city_at(cur_x, cur_y)
        if c is not None and seen[i]:
            info = c["name"] + " (" + str(c["pop"]) + ")"
        foe = best_defender(cur_x, cur_y)
        if foe is not None and vis[i]:
            info = info + "  " + tr("civ" + str(foe["o"])) + " " + tr(UNITS[foe["t"]])
            if sel >= 0:
                info = info + " " + str(int(odds(units[sel], foe) * 100)) + "%"
        text(info, 3, 171, 13)
    if message_t > 0:
        rectfill(0, 0, 320, 9, 0)
        text(message, 3, 1, 10)
    elif state == "ai":
        rectfill(0, 0, 320, 9, 0)
        text(tr("their_turn"), 3, 1, 13)


def panel(title):
    rectfill(30, 20, 260, 140, 17)
    rect(30, 20, 260, 140, 13)
    text(title, 40, 26, 10)


def draw_city():
    c = city_open
    yields = worked(c)
    panel(c["name"])
    text(tr("pop") + " " + str(c["pop"]) + "   " + tr("food") + " " + str(c["food"]) + "/" + str(grow_need(c)) +
         " (" + str(yields[0] - c["pop"] * 2) + ")", 40, 36, 7)
    text(tr("prod") + " " + str(yields[1]) + "   " + tr("sci") + " " + str(city_sci(c)), 40, 45, 7)
    for i in range(len(list_items)):
        item = list_items[i]
        turns = max(1, (item_cost(item) - c["prod"] + yields[1] - 1) // max(1, yields[1]))
        col = 10 if i == menu else 7
        text(("> " if i == menu else "  ") + tr(item), 40, 56 + i * 11, col)
        text(str(item_cost(item)) + "  " + str(turns) + " " + tr("turns"), 200, 56 + i * 11, col)
    text(tr("city_keys"), 40, 150, 13)


def draw_tech():
    panel(tr("research"))
    for i in range(len(list_items)):
        t = list_items[i]
        col = 10 if i == menu else 7
        text(("> " if i == menu else "  ") + tr(TECHS[t]), 40, 56 + i * 11, col)
        text(str(TECH_COST[t]), 220, 56 + i * 11, col)
    text(tr("unlocks"), 40, 40, 13)
    if menu < len(list_items):
        text(tr("u_" + TECHS[list_items[menu]]), 120, 40, 7)
    text(tr("city_keys"), 40, 150, 13)


def draw():
    cls(0)
    if state == "title":
        cls(17)
        sspr(32, 64, 16, 16, 64, 24, 32, 32)  # the Spire (cell 34), twice as big
        text(tr("title"), 110, 36, 10)
        text(tr("tagline"), 20, 70, 7)
        if has_save:
            text(("> " if menu == 0 else "  ") + tr("continue"), 100, 92, 7)
            text(("> " if menu == 1 else "  ") + tr("new_game"), 100, 104, 7)
        else:
            text("> " + tr("new_game"), 100, 98, 7)
        text(tr("keys1"), 20, 126, 13)
        text(tr("keys2"), 20, 136, 13)
        text(tr("best") + " " + str(load("best", 0)) + "   " + tr("wins") + " " + str(load("wins", 0)), 20, 150, 6)
        return
    if state == "making":
        cls(17)
        text(tr("making"), 100, 86, 7)
        return
    if state == "end":
        cls(17)
        text(tr("end_" + result), 30, 50, 10 if result != "lost" else 8)
        text(tr("score") + " " + str(final), 30, 70, 7)
        text(tr("turn") + " " + str(turn), 30, 82, 7)
        text(tr("press"), 30, 110, 13)
        return
    draw_map()
    draw_hud()
    if state == "city":
        draw_city()
    if state == "tech":
        draw_tech()
