# Thistledown Farm - a farming life game for the KITE-32, written in KITE Python.
# Grandpa's old farm is yours now. You have one season (14 days) until the Harvest Fair:
# till the soil, plant and water, chop wood, fish in the pond, keep chickens, help your
# neighbour Wren, and ship what you grow. Your farm is saved every night.
#
# Arrows: walk.  A: use the tool in your hand.  C / D: previous / next tool.
# B: eat something.  START: pause.  At the market stall, A opens the shop.
import math
import random

W = 40
H = 24
TILE = 16
VIEW_H = 156
DAY_LEN = 5760           # frames from 6:00 to 22:00 (one game minute = 6 frames)
SEASON = 14

# ---------------- the farm ----------------
def make_map():
    rows = []
    for y in range(H):
        row = []
        for x in range(W):
            c = "."
            if x == 0 or y == 0 or x == W - 1 or y == H - 1:
                c = "#"
            elif (x * 7 + y * 13) % 17 == 0:
                c = ","
            row.append(c)
        rows.append(row)
    # the pond
    for y in range(12, 20):
        for x in range(28, 37):
            if ((x - 32) / 4.2) ** 2 + ((y - 15.5) / 3.4) ** 2 < 1:
                rows[y][x] = "~"
    # paths from the house to the field, the stall and the pond
    for x in range(4, 34):
        rows[6][x] = "="
    for y in range(6, 11):
        rows[y][20] = "="
    # trees along the edges and a few rocks in the field
    for i in range(36):
        x = (i * 11) % (W - 4) + 2
        y = 1 + (i * 7) % 3 if i % 2 == 0 else H - 2 - (i * 5) % 3
        if rows[y][x] == "." or rows[y][x] == ",":
            rows[y][x] = "T"
    for i in range(10):
        x = 2 + (i * 3) % 5
        y = 9 + i
        if y < H - 2:
            rows[y][x] = "T"
    for i in range(9):
        rows[10 + (i * 5) % 9][13 + (i * 7) % 13] = "r"
    return rows


def blocked(x, y):
    if x < 0 or y < 0 or x >= W or y >= H:
        return True
    c = tiles[y][x]
    if c == "#" or c == "~" or c == "T" or c == "r" or c == "s":
        return True
    if 3 <= x <= 5 and 2 <= y <= 4:      # the house
        return True
    if 10 <= x <= 11 and 3 <= y <= 4:    # the coop
        return True
    if 33 <= x <= 34 and 3 <= y <= 4:    # the market stall
        return True
    if x == 7 and y == 4:                # the shipping bin
        return True
    if wren_here() and x == WREN_X and y == WREN_Y:
        return True
    return False


WREN_X = 9
WREN_Y = 7
SEEDS = {"turnip": [24, 20, 4, 0], "strawberry": [25, 60, 6, 3], "pumpkin": [26, 100, 9, 0]}  # sprite, price, days, regrow
PRICES = {"turnip": 45, "strawberry": 80, "pumpkin": 300, "egg": 50, "fish": 60, "wood": 6}
FOOD = {"egg": 20, "fish": 25, "strawberry": 15, "turnip": 10}
TOOLS = ["hoe", "can", "axe", "rod", "hand", "turnip", "strawberry", "pumpkin", "sprinkler", "hay"]
TOOL_SPRITE = {"hoe": 32, "can": 33, "axe": 34, "rod": 35, "hand": 36, "turnip": 24, "strawberry": 25,
               "pumpkin": 26, "sprinkler": 37, "hay": 30}
SHOP = [["seed_turnip", "turnip", 20], ["seed_strawberry", "strawberry", 60], ["seed_pumpkin", "pumpkin", 100],
        ["hay", "hay", 10], ["chicken", "chicken", 300], ["sprinkler", "sprinkler", 250], ["big_can", "big_can", 500]]
REQUESTS = [["turnip", 5], ["egg", 3], ["fish", 2], ["strawberry", 4], ["pumpkin", 1], ["wood", 15]]


def new_farm():
    f = obj()
    f.day = 1
    f.season = 1
    f.gold = 300
    f.earned = 0
    f.inv = {"turnip_seeds": 15, "strawberry_seeds": 0, "pumpkin_seeds": 0, "turnip": 0, "strawberry": 0,
             "pumpkin": 0, "egg": 0, "fish": 0, "wood": 0, "hay": 0, "sprinkler": 0}
    f.soil = {}          # "x,y" -> 1 dry, 2 wet
    f.crops = {}         # "x,y" -> [kind, days grown, dry days, harvested before]
    f.sprinklers = []
    f.chickens = 0
    f.trough = 0
    f.eggs = 0
    f.big_can = False
    f.hearts = 0
    f.request = None     # [item, count, last day]
    f.rain = False
    f.shipped = {}
    return f


tiles = make_map()
farm = new_farm()

# ---------------- you ----------------
px = 4.5 * TILE
py = 5.5 * TILE
face = 0                 # 0 down, 1 up, 2 right, 3 left
walk_t = 0
tool = 0
energy = 100
water = 40
clock = 0                # frames since 6:00
state = "title"          # title, play, shop, fish, night, fair, pause, talk
menu = 0
timer = 0
message = ""
message_timer = 0
fish_t = 0
fish_bite = 0
night_gold = 0
has_save = load("farm", None) is not None
chicken_pos = [[11.5, 6.5], [9.5, 5.5], [13.0, 5.0], [12.0, 7.0]]


def key(x, y):
    return str(x) + "," + str(y)


def say(text_key):
    global message, message_timer
    message = tr(text_key)
    message_timer = 150


def say_text(t):
    global message, message_timer
    message = t
    message_timer = 150


def front():
    tx = int(px // TILE)
    ty = int(py // TILE)
    if face == 0:
        ty += 1
    elif face == 1:
        ty -= 1
    elif face == 2:
        tx += 1
    else:
        tx -= 1
    return [tx, ty]


def wren_here():
    return farm.request is not None or farm.day % 3 == 2


def tired(cost):
    global energy
    if energy < cost:
        say("too_tired")
        return True
    energy -= cost
    return False


# ---------------- saving ----------------
def save_farm():
    rows = []
    for r in tiles:
        rows.append("".join(r))
    save("farm", {"day": farm.day, "season": farm.season, "gold": farm.gold, "earned": farm.earned,
                  "inv": farm.inv, "soil": farm.soil, "crops": farm.crops, "sprinklers": farm.sprinklers,
                  "chickens": farm.chickens, "trough": farm.trough, "eggs": farm.eggs, "big_can": farm.big_can,
                  "hearts": farm.hearts, "request": farm.request, "rain": farm.rain, "map": rows})


def load_farm():
    global tiles, farm
    d = load("farm", None)
    farm = new_farm()
    for k in ["day", "season", "gold", "earned", "inv", "soil", "crops", "sprinklers", "chickens", "trough",
              "eggs", "big_can", "hearts", "request", "rain"]:
        if k in d:
            setattr_farm(k, d[k])
    tiles = []
    for r in d["map"]:
        row = []
        for i in range(len(r)):
            row.append(r[i])
        tiles.append(row)


def setattr_farm(k, v):
    # KITE Python has no setattr, so each field is set by name
    if k == "day":
        farm.day = v
    elif k == "season":
        farm.season = v
    elif k == "gold":
        farm.gold = v
    elif k == "earned":
        farm.earned = v
    elif k == "inv":
        for name in v:
            farm.inv[name] = v[name]
    elif k == "soil":
        farm.soil = v
    elif k == "crops":
        farm.crops = v
    elif k == "sprinklers":
        farm.sprinklers = v
    elif k == "chickens":
        farm.chickens = v
    elif k == "trough":
        farm.trough = v
    elif k == "eggs":
        farm.eggs = v
    elif k == "big_can":
        farm.big_can = v
    elif k == "hearts":
        farm.hearts = v
    elif k == "request":
        farm.request = v
    elif k == "rain":
        farm.rain = v


# ---------------- using tools ----------------
def water_tile(x, y):
    k = key(x, y)
    if k in farm.soil:
        farm.soil[k] = 2
        return True
    return False


def use_tool():
    global water, state, fish_t, fish_bite, energy
    t = front()
    x = t[0]
    y = t[1]
    if x < 0 or y < 0 or x >= W or y >= H:
        return
    c = tiles[y][x]
    k = key(x, y)
    name = TOOLS[tool]
    if name == "hoe":
        if c == "r":
            if not tired(4):
                tiles[y][x] = "."
                sfx(160, 0.15, "noise")
        elif (c == "." or c == ",") and not blocked(x, y) and k not in farm.soil:
            if not tired(2):
                farm.soil[k] = 1
                tiles[y][x] = "."
                sfx(200, 0.08, "noise")
    elif name == "can":
        if c == "~":
            water = 80 if farm.big_can else 40
            say("refilled")
            sfx(300, 0.2, "noise")
        elif k in farm.soil:
            if water <= 0:
                say("can_empty")
            elif not tired(1):
                water -= 1
                n = 0
                if farm.big_can:
                    for d in [-1, 0, 1]:
                        if face < 2:
                            water_tile(x + d, y)
                        else:
                            water_tile(x, y + d)
                water_tile(x, y)
                sfx(700, 0.06, "triangle")
    elif name == "axe":
        if c == "T":
            if not tired(4):
                tiles[y][x] = "s"
                farm.inv["wood"] += 3
                say("got_wood")
                sfx(120, 0.2, "noise")
        elif c == "s":
            if not tired(3):
                tiles[y][x] = "."
                farm.inv["wood"] += 2
                sfx(140, 0.2, "noise")
    elif name == "rod":
        if c == "~" and not tired(3):
            state = "fish"
            fish_t = 0
            fish_bite = 60 + randint(0, 150)
            sfx(500, 0.1, "triangle")
    elif name == "hand":
        interact(x, y, k)
    elif name == "turnip" or name == "strawberry" or name == "pumpkin":
        if farm.inv[name + "_seeds"] <= 0:
            say("no_seeds")
        elif k in farm.soil and k not in farm.crops:
            farm.crops[k] = [name, 0, 0, 0]
            farm.inv[name + "_seeds"] -= 1
            sfx(900, 0.04, "triangle")
    elif name == "sprinkler":
        if farm.inv["sprinkler"] > 0 and (c == "." or c == ",") and not blocked(x, y) and k not in farm.soil:
            farm.sprinklers.append([x, y])
            tiles[y][x] = "p"
            farm.inv["sprinkler"] -= 1
            say("placed")
    elif name == "hay":
        if 10 <= x <= 11 and 3 <= y <= 5:
            if farm.inv["hay"] > 0:
                farm.inv["hay"] -= 1
                farm.trough += 1
                say("fed")
            else:
                say("no_hay")


def ripe(crop):
    days = SEEDS[crop[0]][2]
    if crop[3] > 0:
        days = SEEDS[crop[0]][3]
    return crop[1] >= days


def interact(x, y, k):
    global state, menu
    if k in farm.crops:
        crop = farm.crops[k]
        if crop[0] == "dead":
            farm.crops.pop(k)
            return
        if ripe(crop):
            farm.inv[crop[0]] += 1
            say("got_" + crop[0])
            sfx(1100, 0.06, "triangle")
            if SEEDS[crop[0]][3] > 0:
                crop[1] = 0
                crop[3] += 1
            else:
                farm.crops.pop(k)
        return
    if x == 7 and y == 4:
        ship()
        return
    if 33 <= x <= 34 and 3 <= y <= 4:
        if clock < 3 * 360 or clock > 11 * 360:
            say("stall_closed")
        else:
            state = "shop"
            menu = 0
        return
    if 10 <= x <= 11 and 3 <= y <= 4:
        if farm.eggs > 0:
            farm.inv["egg"] += farm.eggs
            farm.eggs = 0
            say("got_egg")
        elif farm.chickens == 0:
            say("coop_empty")
        else:
            say("coop_hay")
        return
    if 3 <= x <= 5 and 2 <= y <= 4:
        sleep()
        return
    if wren_here() and x == WREN_X and y == WREN_Y:
        talk_wren()


def ship():
    n = 0
    for item in ["turnip", "strawberry", "pumpkin", "egg", "fish", "wood"]:
        if farm.inv[item] > 0:
            farm.shipped[item] = farm.shipped.get(item, 0) + farm.inv[item]
            n += farm.inv[item]
            farm.inv[item] = 0
    if n == 0:
        say("bin_empty")
    else:
        say("shipped")
        sfx(600, 0.15, "square")


def talk_wren():
    r = farm.request
    if r is None:
        farm.request = [REQUESTS[(farm.day // 3) % len(REQUESTS)][0], REQUESTS[(farm.day // 3) % len(REQUESTS)][1], farm.day + 3]
        r = farm.request
        say_text(tr("wren_ask") + " " + str(r[1]) + " " + tr("item_" + r[0]) + "?")
        return
    if farm.inv[r[0]] >= r[1]:
        farm.inv[r[0]] -= r[1]
        farm.gold += 250
        farm.earned += 250
        farm.hearts = min(5, farm.hearts + 1)
        farm.request = None
        say("wren_thanks")
        sfx(1320, 0.3, "triangle")
    else:
        say_text(tr("wren_wait") + " " + str(r[1]) + " " + tr("item_" + r[0]))


def eat():
    global energy
    for item in ["fish", "egg", "strawberry", "turnip"]:
        if farm.inv[item] > 0 and energy < 100:
            farm.inv[item] -= 1
            energy = min(100, energy + FOOD[item])
            say("ate")
            sfx(400, 0.1, "triangle")
            return
    say("nothing_to_eat")


def buy(i):
    item = SHOP[i]
    price = item[2]
    if farm.gold < price:
        say("no_gold")
        return
    if item[1] == "chicken":
        if farm.chickens >= 4:
            say("coop_full")
            return
        farm.chickens += 1
    elif item[1] == "big_can":
        if farm.big_can:
            say("have_it")
            return
        farm.big_can = True
    elif item[1] == "hay" or item[1] == "sprinkler":
        farm.inv[item[1]] += 1
    else:
        farm.inv[item[1] + "_seeds"] += 1
    farm.gold -= price
    sfx(880, 0.08, "square")
    say("bought")


# ---------------- days and nights ----------------
def sleep():
    global state, timer, night_gold, energy, clock, px, py, face, water
    night_gold = 0
    for item in farm.shipped:
        night_gold += PRICES[item] * farm.shipped[item]
    farm.shipped = {}
    farm.gold += night_gold
    farm.earned += night_gold
    for s in farm.sprinklers:
        for dy in [-1, 0, 1]:
            for dx in [-1, 0, 1]:
                water_tile(s[0] + dx, s[1] + dy)
    for k in farm.crops:
        crop = farm.crops[k]
        if crop[0] == "dead":
            continue
        wet = farm.rain or farm.soil.get(k, 1) == 2
        if wet:
            crop[1] += 1
            crop[2] = 0
        else:
            crop[2] += 1
            if crop[2] >= 3:
                crop[0] = "dead"
    for k in farm.soil:
        farm.soil[k] = 1
    laid = min(farm.chickens, farm.trough)
    farm.trough -= laid
    farm.eggs += laid
    if farm.request is not None and farm.day >= farm.request[2]:
        farm.request = None
    farm.day += 1
    farm.rain = (farm.day * 7919 + farm.season * 31) % 100 < 25
    energy = 100
    water = 80 if farm.big_can else 40
    clock = 0
    px = 4.5 * TILE
    py = 5.5 * TILE
    face = 0
    state = "night"
    timer = 0
    save_farm()
    sfx(220, 0.5, "sine")


def medal():
    if farm.earned >= 6000:
        return "gold"
    if farm.earned >= 3000:
        return "silver"
    if farm.earned >= 1000:
        return "bronze"
    return "none"


# ---------------- the loop ----------------
def move():
    global px, py, face, walk_t
    dx = 0
    dy = 0
    if btn(LEFT):
        dx = -1.3
        face = 3
    if btn(RIGHT):
        dx = 1.3
        face = 2
    if btn(UP):
        dy = -1.3
        face = 1
    if btn(DOWN):
        dy = 1.3
        face = 0
    if dx != 0 or dy != 0:
        walk_t += 1
    nx = px + dx
    if not blocked(int((nx - 5) // TILE), int(py // TILE)) and not blocked(int((nx + 5) // TILE), int(py // TILE)):
        px = nx
    ny = py + dy
    if not blocked(int(px // TILE), int((ny - 2) // TILE)) and not blocked(int(px // TILE), int((ny + 6) // TILE)):
        py = ny


def update():
    global state, timer, clock, tool, menu, message_timer, fish_t, has_save, farm, tiles
    timer += 1
    if message_timer > 0:
        message_timer -= 1
    if state == "title":
        if btnp(UP) or btnp(DOWN):
            menu = 1 - menu
        if btnp(A) or btnp(START):
            if menu == 0 and has_save:
                load_farm()
            else:
                farm = new_farm()
                tiles = make_map()
            state = "play"
            say("morning")
        return
    if state == "night":
        if timer > 40 and (btnp(A) or btnp(START)):
            if farm.day > SEASON:
                state = "fair"
                timer = 0
            else:
                state = "play"
                say("rainy" if farm.rain else "morning")
        return
    if state == "fair":
        if timer > 60 and (btnp(A) or btnp(START)):
            farm.day = 1
            farm.season += 1
            farm.earned = 0
            farm.crops = {}
            save_farm()
            state = "play"
            say("new_season")
        return
    if state == "shop":
        if btnp(UP):
            menu = (menu - 1) % len(SHOP)
        if btnp(DOWN):
            menu = (menu + 1) % len(SHOP)
        if btnp(A):
            buy(menu)
        if btnp(B):
            state = "play"
        return
    if state == "fish":
        fish_t += 1
        if btnp(A):
            if fish_t >= fish_bite and fish_t < fish_bite + 40:
                farm.inv["fish"] += 1
                say("got_fish")
                sfx(1200, 0.2, "triangle")
            else:
                say("fish_gone")
            state = "play"
        elif fish_t > fish_bite + 40:
            say("fish_gone")
            state = "play"
        elif fish_t == fish_bite:
            sfx(1500, 0.05, "square")
        return
    if btnp(START):
        state = "pause" if state == "play" else "play"
        return
    if state == "pause":
        return
    clock += 1
    if clock >= DAY_LEN:
        say("too_late")
        sleep()
        return
    if btnp(C):
        tool = (tool - 1) % len(TOOLS)
    if btnp(D):
        tool = (tool + 1) % len(TOOLS)
    if btnp(B):
        eat()
    if mouse_btnp(0) and mouse_y() > VIEW_H:
        tool = min(len(TOOLS) - 1, max(0, (mouse_x() - 4) // 22))
    move()
    if btnp(A):
        use_tool()


# ---------------- drawing ----------------
def clock_text():
    minutes = 6 * 60 + clock // 6
    h = minutes // 60
    m = (minutes % 60) // 10 * 10
    return str(h) + ":" + ("0" if m == 0 else "") + str(m)


def crop_sprite(crop):
    if crop[0] == "dead":
        return 23
    days = SEEDS[crop[0]][2]
    if crop[3] > 0:
        days = SEEDS[crop[0]][3]
    if crop[1] >= days:
        return {"turnip": 18, "strawberry": 20, "pumpkin": 22}[crop[0]]
    if crop[1] * 2 >= days:
        return {"turnip": 17, "strawberry": 19, "pumpkin": 21}[crop[0]]
    return 16


def draw_world():
    cx = int(min(max(px - SCREEN_W / 2, 0), W * TILE - SCREEN_W))
    cy = int(min(max(py - VIEW_H / 2, 0), H * TILE - VIEW_H))
    x0 = cx // TILE
    y0 = cy // TILE
    for ty in range(y0, min(H, y0 + VIEW_H // TILE + 2)):
        row = tiles[ty]
        for tx in range(x0, min(W, x0 + SCREEN_W // TILE + 2)):
            c = row[tx]
            sx = tx * TILE - cx
            sy = ty * TILE - cy
            k = key(tx, ty)
            if c == "~":
                spr(5, sx, sy)
            elif c == "=":
                spr(4, sx, sy)
            elif k in farm.soil:
                spr(3 if farm.soil[k] == 2 or farm.rain else 2, sx, sy)
            else:
                spr(1 if c == "," else 0, sx, sy)
            if c == "#":
                spr(6, sx, sy)
            elif c == "r":
                spr(7, sx, sy)
            elif c == "s":
                spr(31, sx, sy)
            elif c == "p":
                spr(37, sx, sy)
            if k in farm.crops:
                spr(crop_sprite(farm.crops[k]), sx, sy)
    # tall things in order from back to front
    spr(42, 3 * TILE - cx, 2 * TILE - cy - 8, False, 3, 3)
    spr(56, 10 * TILE - cx, 3 * TILE - cy - 8, False, 2, 2)
    spr(61, 33 * TILE - cx, 3 * TILE - cy - 8, False, 2, 2)
    spr(47, 7 * TILE - cx, 4 * TILE - cy)
    for i in range(farm.chickens):
        p = chicken_pos[i]
        wob = math.sin(timer * 0.05 + i * 2) * 6
        spr(45 + (timer // 20 + i) % 2, int(p[0] * TILE + wob) - cx, int(p[1] * TILE) - cy, wob < 0)
    if wren_here():
        spr(14 + (timer // 40) % 2, WREN_X * TILE - cx, WREN_Y * TILE - cy)
    me_drawn = False
    for ty in range(y0, min(H, y0 + VIEW_H // TILE + 3)):
        if not me_drawn and ty * TILE > py:
            draw_me(cx, cy)
            me_drawn = True
        row = tiles[ty]
        for tx in range(x0, min(W, x0 + SCREEN_W // TILE + 2)):
            if row[tx] == "T":
                spr(40, tx * TILE - cx - 8, ty * TILE - cy - 16, False, 2, 2)
    if not me_drawn:
        draw_me(cx, cy)
    if farm.rain:
        for i in range(24):
            spr(38, (i * 53 + timer * 3) % SCREEN_W, (i * 37 + timer * 5) % VIEW_H)
    # evening and night: dark lines over the picture
    if clock > 4800:
        step = 2 if clock > 5300 else 3
        for y in range(0, VIEW_H, step):
            line(0, y, SCREEN_W, y, 17)


def draw_me(cx, cy):
    frame = (walk_t // 8) % 2
    s = [8, 10, 12, 12][face] + frame
    spr(s, int(px) - 8 - cx, int(py) - 12 - cy, face == 3)


def draw_hud():
    rectfill(0, VIEW_H, SCREEN_W, SCREEN_H - VIEW_H, 21)
    for i in range(len(TOOLS)):
        x = 4 + i * 22
        rect(x - 1, VIEW_H + 3, 20, 20, 10 if i == tool else 22)
        spr(TOOL_SPRITE[TOOLS[i]], x + 1, VIEW_H + 4)
        n = -1
        name = TOOLS[i]
        if name == "turnip" or name == "strawberry" or name == "pumpkin":
            n = farm.inv[name + "_seeds"]
        elif name == "sprinkler" or name == "hay":
            n = farm.inv[name]
        elif name == "can":
            n = water
        if n >= 0:
            text(str(n), x + 1, VIEW_H + 15, 7)
    rectfill(0, 0, SCREEN_W, 11, 0)
    text(tr("day") + " " + str(farm.day) + "/" + str(SEASON) + "  " + clock_text(), 3, 2, 7)
    text(str(farm.gold) + " g", 160, 2, 10)
    rect(232, 2, 52, 7, 5)
    rectfill(233, 3, energy // 2, 5, 11 if energy > 30 else 8)
    for i in range(farm.hearts):
        circfill(292 + i * 6, 5, 2, 14)
    if message_timer > 0:
        w = len(message) * 8
        rectfill(SCREEN_W // 2 - w // 2 - 3, VIEW_H - 14, w + 6, 11, 0)
        text(message, SCREEN_W // 2 - w // 2, VIEW_H - 12, 7)


def panel(x, y, w, h):
    rectfill(x, y, w, h, 0)
    rect(x, y, w, h, 22)


def draw():
    if state == "title":
        cls(46)
        for i in range(12):
            spr(40, (i * 61) % SCREEN_W - 8, 120 + (i * 17) % 40, False, 2, 2)
        panel(10, 30, 300, 90)
        text(tr("title"), 96, 40, 10)
        text(tr("tagline"), 20, 56, 7)
        if has_save:
            text(("> " if menu == 0 else "  ") + tr("continue"), 60, 80, 7)
            text(("> " if menu == 1 else "  ") + tr("new_farm"), 60, 92, 7)
        else:
            text("> " + tr("new_farm"), 60, 86, 7)
        text(tr("keys"), 20, 108, 13)
        return
    draw_world()
    draw_hud()
    t = TOOLS[tool]
    if state == "shop":
        panel(40, 24, 240, 110)
        text(tr("shop_title"), 52, 30, 10)
        for i in range(len(SHOP)):
            item = SHOP[i]
            c = 10 if i == menu else 7
            text(("> " if i == menu else "  ") + tr(item[0]), 52, 44 + i * 11, c)
            text(str(item[2]) + " g", 226, 44 + i * 11, c)
        text(tr("shop_keys"), 52, 124, 13)
    if state == "fish":
        panel(100, 50, 120, 30)
        if fish_t >= fish_bite and fish_t < fish_bite + 40:
            text(tr("bite"), 132, 60, 8)
        else:
            text(tr("waiting"), 116, 60, 7)
    if state == "night":
        cls(17)
        text(tr("night"), 40, 40, 7)
        text(tr("sold") + " " + str(night_gold) + " g", 40, 60, 10)
        text(tr("day") + " " + str(farm.day) + "/" + str(SEASON), 40, 76, 7)
        text(tr("weather_rain") if farm.rain else tr("weather_sun"), 40, 88, 12 if farm.rain else 10)
        text(tr("saved"), 40, 104, 13)
        text(tr("press"), 40, 140, 10)
    if state == "fair":
        cls(1)
        text(tr("fair"), 40, 30, 10)
        text(tr("earned") + " " + str(farm.earned) + " g", 40, 50, 7)
        text(tr("medal") + " " + tr("medal_" + medal()), 40, 66, 10)
        text(tr("hearts") + " " + str(farm.hearts), 40, 82, 14)
        text(tr("fair_next"), 40, 110, 7)
        text(tr("press"), 40, 140, 10)
    if state == "pause":
        panel(110, 66, 100, 20)
        text(tr("paused"), 136, 72, 10)
