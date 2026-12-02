# Hollow Lantern - a point-and-click adventure for the KITE-32, written in KITE Python.
# Fog lies on Gullrock Isle and the great lantern has gone dark. Tamsin, the keeper's apprentice,
# finds out why and lights it again.
#
# Mouse: point and click; choose Look, Use or Talk below, click an item to hold it and click
# something to use it there (or on another item to combine them).
# Keys: arrows move the pointer, A clicks, B changes the verb, C asks for a hint, D jumps to the next
# hotspot. The game saves itself after every step.
import math
import random

VIEW_H = 130
FEET = 122
PANEL_Y = 140

# sprite cells (see scripts/tools/art/hollow_lantern.lua)
PLASTER = 0
PLANK = 1
STONE = 2
GRASS = 3
COBBLE = 4
WATER = 5
ROCK = 6
SAND = 7
CAVE = 8
BRICK = 9
JETTY = 10
CURSOR = 11
CURSOR_HOT = 12
SOIL = 13
WINDOW = 14
SHELF_LAMP = 15
SHELF = 80
SPARK = 87

ITEM_SPR = {"key": 16, "lamp": 17, "lamp_oil": 18, "lamp_lit": 19, "matches_wet": 20, "matches": 21,
            "trowel": 22, "worms": 23, "oil": 24, "knife": 25, "rope": 26, "sailcloth": 27, "twine": 28,
            "wick": 29, "nail": 30, "crowbar": 31, "lens": 32}
HEAD = {"t": 40, "o": 86, "m": 42, "f": 43, "i": 44}
NAME = {"t": "n_tamsin", "o": "n_odran", "m": "n_maud", "f": "n_fen", "i": "n_ivo"}
WHO = {"odran": "o", "maud": "m", "fen": "f", "ivo": "i"}
VERBS = ["v_look", "v_use", "v_talk"]
SCENES = ["sc_cottage", "sc_yard", "sc_village", "sc_jetty", "sc_cliff", "sc_cave", "sc_base", "sc_stair",
          "sc_lantern"]
MIN_X = [10, 6, 6, 6, 6, 34, 6, 10, 12]
MAX_X = [300, 314, 314, 290, 258, 300, 314, 300, 300]
OUTSIDE = [False, True, True, True, True, False, True, False, False]

# where each exit leads: [scene, x]
EXITS = {"door0": [1, 46], "cottage": [0, 284], "to_light": [6, 290], "to_village": [2, 24],
         "to_yard": [1, 296], "to_jetty": [3, 24], "to_cliff": [4, 30], "to_village2": [2, 296],
         "to_village3": [2, 156], "climb_up": [4, 236], "to_yard2": [1, 24], "down": [6, 160],
         "up": [8, 40], "down8": [7, 280]}

# what each person replies (lists of [speaker, text]) and what you can ask them: [question, reply, condition]
DLG = {
    "o_hi": [["o", "o_hi1"], ["o", "o_hi2"]],
    "o_again": [["o", "o_again"]],
    "o_what": [["o", "o_what1"], ["o", "o_what2"]],
    "o_key": [["o", "o_key1"], ["o", "o_key2"]],
    "o_how": [["o", "o_how1"], ["o", "o_how2"]],
    "o_who": [["o", "o_who1"], ["o", "o_who2"]],
    "o_bye": [["o", "o_bye"]],
    "m_hi": [["m", "m_hi1"], ["m", "m_hi2"]],
    "m_again": [["m", "m_again"]],
    "m_oil": [["m", "m_oil1"], ["m", "m_oil2"]],
    "m_knife_no": [["m", "m_knife_no"]],
    "m_knife_yes": [["m", "m_knife_yes1"], ["m", "m_knife_yes2"]],
    "m_saw": [["m", "m_saw1"], ["m", "m_saw2"]],
    "m_bye": [["m", "m_bye"]],
    "f_hi": [["f", "f_hi1"], ["f", "f_hi2"]],
    "f_again": [["f", "f_again"]],
    "f_saw": [["f", "f_saw1"], ["f", "f_saw2"], ["f", "f_saw3"]],
    "f_early": [["f", "f_early1"], ["f", "f_early2"]],
    "f_bye": [["f", "f_bye"]],
    "i_hi": [["i", "i_hi1"]],
    "i_again": [["i", "i_again"]],
    "i_dark": [["i", "i_dark1"], ["i", "i_dark2"]],
    "i_confess": [["i", "i_conf1"], ["i", "i_conf2"], ["i", "i_conf3"], ["i", "i_conf4"], ["i", "i_conf5"]],
    "i_smug": [["i", "i_smug1"], ["i", "i_smug2"]],
    "i_bye": [["i", "i_bye"]],
}
ASK = {
    "o": [["q_what", "o_what", ""], ["q_key", "o_key", "!got_key"], ["q_how", "o_how", ""],
          ["q_who", "o_who", "seen_lantern"], ["q_bye", "o_bye", ""]],
    "m": [["q_oil", "m_oil", "!traded"], ["q_knife", "m_knife_no", "!traded"],
          ["q_knife", "m_knife_yes", "traded,!got_knife"], ["q_saw", "m_saw", ""], ["q_bye", "m_bye", ""]],
    "f": [["q_fsaw", "f_saw", ""], ["q_early", "f_early", ""], ["q_bye", "f_bye", ""]],
    "i": [["q_dark", "i_dark", "!confessed"], ["q_nail", "i_confess", "@nail"], ["q_smug", "i_smug", "confessed"],
          ["q_bye", "i_bye", ""]],
}
# using an item on a person or thing: [item, target, what happens]
COMBOS = [["oil", "lamp", "fill"], ["matches", "lamp_oil", "light"], ["matches", "lamp", "no_oil"],
          ["matches_wet", "lamp_oil", "wet"], ["matches_wet", "lamp", "wet"], ["sailcloth", "twine", "wick"]]

state = "title"
menu = 0
tick = 0
shake = 0
flash = 0
scene = 0
px = 150
tx = 150
face = False
walking = False
pending = None
flags = {}
inv = []
held = ""
verb = 0
hints = 0
acts = 0
ticks = 0
falls = 0
queue = []
typed = 0
after = ""
talk_with = ""
opts = []
opt_hover = -1
spots = []
hover = -1
cur_x = 160
cur_y = 90
last_mx = -1
last_my = -1
parts = []
fog = []
end_t = 0
scene_t = 0
has_save = False
best = load("best", 0)
wins = load("wins", 0)


def has(f):
    return f in flags


def setf(f):
    flags[f] = 1


def give(item):
    inv.append(item)
    sfx(660, 0.08, "triangle")
    sfx(880, 0.1, "triangle")


def take(item):
    if item in inv:
        inv.remove(item)


def swap_item(old, new):
    i = inv.index(old)
    inv[i] = new


def say(who, key):
    global typed
    queue.append([who, key])
    if len(queue) == 1:
        typed = 0


def wrap(s, width):
    out = []
    line = ""
    for w in s.split(" "):
        if line == "":
            line = w
        elif len(line) + 1 + len(w) <= width:
            line = line + " " + w
        else:
            out.append(line)
            line = w
    if line != "":
        out.append(line)
    return out


def burst(x, y, c, n):
    for i in range(n):
        p = obj()
        p.x = x
        p.y = y
        p.vx = random.random() * 3 - 1.5
        p.vy = random.random() * -2.5 - 0.5
        p.c = c
        p.t = 20 + random.randint(0, 20)
        parts.append(p)


# ---------------------------------------------------------------- saving
def autosave():
    fl = []
    for k in flags:
        fl.append(k)
    save("game", {"scene": scene, "px": px, "flags": fl, "inv": inv, "hints": hints, "acts": acts,
                  "ticks": ticks, "falls": falls})


def new_game():
    global scene, px, tx, flags, inv, held, verb, hints, acts, ticks, falls, queue, state, pending, walking
    scene = 0
    px = 150
    tx = 150
    flags = {}
    inv = []
    held = ""
    verb = 0
    hints = 0
    acts = 0
    ticks = 0
    falls = 0
    queue = []
    pending = None
    walking = False
    state = "play"
    make_spots()
    say("t", "intro1")
    say("t", "intro2")
    autosave()


def continue_game():
    global scene, px, tx, flags, inv, hints, acts, ticks, falls, state, held, verb, queue, pending, walking
    d = load("game", 0)
    scene = d["scene"]
    px = d["px"]
    tx = px
    flags = {}
    for f in d["flags"]:
        flags[f] = 1
    inv = d["inv"]
    hints = d["hints"]
    acts = d["acts"]
    ticks = d["ticks"]
    falls = d["falls"]
    held = ""
    verb = 0
    queue = []
    pending = None
    walking = False
    state = "play"
    make_spots()


# ---------------------------------------------------------------- hotspots
def spot(out, sid, x, y, w, h, wx, kind):
    out.append([sid, x, y, w, h, wx, kind])


def make_spots():
    global spots
    s = []
    if scene == 0:
        spot(s, "odran", 16, 96, 32, 26, 60, 1)
        spot(s, "stove", 96, 90, 16, 32, 122, 0)
        spot(s, "shelf", 142, 56, 16, 16, 150, 0)
        spot(s, "logbook", 186, 104, 16, 7, 196, 0)
        spot(s, "drawer", 180, 111, 32, 12, 196, 0)
        spot(s, "window", 236, 44, 16, 16, 244, 0)
        spot(s, "door0", 284, 90, 20, 32, 296, 2)
    elif scene == 1:
        spot(s, "cottage", 30, 72, 16, 32, 38, 2)
        spot(s, "shed", 88, 72, 32, 32, 104, 0)
        spot(s, "garden", 150, 102, 64, 16, 182, 0)
        spot(s, "sign", 236, 86, 16, 18, 244, 0)
        spot(s, "to_light", 0, 20, 14, 110, 6, 2)
        spot(s, "to_village", 306, 20, 14, 110, 314, 2)
    elif scene == 2:
        spot(s, "fen", 60, 90, 16, 32, 82, 1)
        spot(s, "well", 88, 94, 24, 24, 114, 0)
        spot(s, "to_cliff", 140, 60, 32, 42, 156, 2)
        spot(s, "board", 184, 86, 16, 18, 192, 0)
        spot(s, "ivo", 240, 90, 16, 32, 226, 1)
        spot(s, "workshop", 206, 30, 84, 56, 250, 0)
        spot(s, "to_yard", 0, 20, 14, 110, 6, 2)
        spot(s, "to_jetty", 306, 20, 14, 110, 314, 2)
    elif scene == 3:
        spot(s, "maud", 60, 90, 16, 32, 84, 1)
        spot(s, "sail", 120, 84, 16, 34, 136, 0)
        if not has("rope_taken"):
            spot(s, "rope", 176, 108, 22, 12, 186, 0)
        spot(s, "boat", 196, 114, 48, 14, 230, 0)
        spot(s, "net", 262, 98, 18, 18, 270, 0)
        spot(s, "to_village2", 0, 20, 14, 110, 6, 2)
    elif scene == 4:
        spot(s, "nest", 112, 40, 24, 16, 124, 0)
        spot(s, "ring", 222, 104, 18, 16, 222, 0)
        spot(s, "edge", 262, 90, 58, 40, 258, 0)
        spot(s, "to_village3", 0, 20, 14, 110, 6, 2)
    elif scene == 5:
        spot(s, "climb_up", 30, 0, 24, 112, 40, 2)
        spot(s, "pool", 96, 116, 64, 12, 130, 0)
        spot(s, "crate", 200, 104, 16, 16, 192, 0)
        spot(s, "sack", 236, 106, 16, 14, 232, 0)
    elif scene == 6:
        spot(s, "tank", 30, 72, 32, 32, 46, 0)
        spot(s, "valve", 68, 90, 16, 16, 76, 0)
        spot(s, "tower_door", 152, 72, 16, 32, 160, 0)
        spot(s, "tower", 124, 0, 72, 70, 140, 0)
        spot(s, "to_yard2", 306, 20, 14, 110, 314, 2)
    elif scene == 7:
        spot(s, "window7", 150, 40, 16, 16, 158, 0)
        spot(s, "down", 0, 50, 22, 80, 12, 2)
        spot(s, "up", 268, 0, 52, 50, 296, 2)
    elif scene == 8:
        spot(s, "down8", 0, 90, 26, 32, 14, 2)
        spot(s, "lantern", 128, 40, 64, 70, 112, 0)
        if not has("nail_taken"):
            spot(s, "nail", 228, 116, 10, 8, 222, 0)
        spot(s, "glass", 240, 8, 72, 70, 270, 0)
    spots = s


def spot_at(x, y):
    for i in range(len(spots)):
        s = spots[i]
        if x >= s[1] and x < s[1] + s[3] and y >= s[2] and y < s[2] + s[4]:
            return i
    return -1


def go_scene(n, x):
    global scene, px, tx, walking, pending, scene_t
    scene = n
    px = x
    tx = x
    walking = False
    pending = None
    make_spots()
    scene_t = 120
    if n == 8:
        setf("climbed")
    sfx(220, 0.05, "noise")


# ---------------------------------------------------------------- what things do
def fall(key):
    global state, shake, falls, end_t
    say("t", key)
    state = "fell"
    end_t = 0
    shake = 14
    falls += 1
    sfx(110, 0.4, "noise")
    sfx(70, 0.5, "saw")


def look(sid):
    if sid == "lantern":
        setf("seen_lantern")
        if not has("lens_in"):
            say("t", "l_lantern")
        elif not has("wick_in"):
            say("t", "l_lantern_wick")
        else:
            say("t", "l_lantern_ready")
        return
    if sid == "window7":
        setf("saw_boat")
    say("t", "l_" + sid)


def use(sid):
    if sid == "shelf":
        if not has("lamp_taken"):
            setf("lamp_taken")
            give("lamp")
            say("t", "got_lamp")
        else:
            say("t", "u_empty")
    elif sid == "drawer":
        if not has("matches_taken"):
            setf("matches_taken")
            give("matches_wet")
            say("t", "got_matches")
        else:
            say("t", "u_empty")
    elif sid == "shed":
        if not has("trowel_taken"):
            setf("trowel_taken")
            give("trowel")
            say("t", "got_trowel")
        else:
            say("t", "u_empty")
    elif sid == "net":
        if not has("twine_taken"):
            setf("twine_taken")
            give("twine")
            say("t", "got_twine")
        else:
            say("t", "u_empty")
    elif sid == "nail":
        setf("nail_taken")
        give("nail")
        say("t", "got_nail")
        make_spots()
    elif sid == "well":
        say("f", "u_well")
    elif sid == "valve":
        if has("valve_open"):
            say("t", "u_valve_open")
        else:
            say("t", "u_valve")
    elif sid == "edge":
        if has("rope_tied"):
            go_scene(5, 60)
        else:
            fall("fall_cliff")
    elif sid == "tower_door":
        if not has("unlocked"):
            say("t", "u_door_locked")
        elif "lamp_lit" in inv:
            go_scene(7, 30)
        else:
            fall("fall_dark")
    elif sid == "crate":
        if has("lens_taken"):
            say("t", "u_empty")
        else:
            say("t", "u_crate")
    elif sid == "lantern":
        if has("lens_in") and has("wick_in"):
            say("t", "u_lantern_flame")
        else:
            look("lantern")
    elif sid == "odran" or sid == "maud" or sid == "fen" or sid == "ivo":
        say("t", "u_person")
    elif sid == "stove" or sid == "logbook" or sid == "garden" or sid == "sail" or sid == "rope" or sid == "boat":
        say("t", "u_" + sid)
    elif sid == "ring" or sid == "window" or sid == "window7":
        say("t", "u_" + sid)
    else:
        say("t", "u_nothing")


def oil_check():
    if has("lamp_filled") and has("valve_open") and "oil" in inv:
        take("oil")
        say("t", "oil_empty")


def use_item(item, sid):
    if item == "key" and sid == "tower_door":
        take("key")
        setf("unlocked")
        say("t", "door_open")
        sfx(330, 0.1, "square")
    elif item == "lamp_lit" and sid == "tower_door" and has("unlocked"):
        go_scene(7, 30)
    elif item == "trowel" and sid == "garden":
        if has("worms_taken"):
            say("t", "u_garden_done")
        else:
            setf("worms_taken")
            give("worms")
            burst(182, 112, 4, 10)
            say("t", "got_worms")
    elif item == "worms" and sid == "maud":
        take("worms")
        give("oil")
        setf("traded")
        say("m", "m_thanks1")
        say("m", "m_thanks2")
    elif item == "oil" and sid == "valve":
        setf("valve_open")
        say("t", "valve_open")
        sfx(180, 0.3, "saw")
        oil_check()
    elif item == "matches_wet" and sid == "stove":
        swap_item("matches_wet", "matches")
        burst(104, 100, 9, 6)
        say("t", "dry_matches")
    elif item == "knife" and sid == "rope":
        setf("rope_taken")
        give("rope")
        say("t", "got_rope")
        make_spots()
    elif item == "knife" and sid == "sail":
        if has("sail_cut"):
            say("t", "u_empty")
        else:
            setf("sail_cut")
            give("sailcloth")
            say("t", "got_sailcloth")
    elif item == "rope" and sid == "ring":
        take("rope")
        setf("rope_tied")
        say("t", "rope_tied")
    elif item == "rope" and sid == "edge":
        say("t", "rope_edge")
    elif item == "crowbar" and sid == "crate":
        if has("lens_taken"):
            say("t", "u_empty")
        else:
            setf("lens_taken")
            give("lens")
            burst(208, 108, 51, 14)
            say("t", "got_lens")
    elif item == "lens" and sid == "lantern":
        take("lens")
        setf("lens_in")
        burst(160, 74, 51, 12)
        say("t", "lens_in")
    elif item == "wick" and sid == "lantern":
        take("wick")
        setf("wick_in")
        say("t", "wick_in")
    elif item == "lamp_lit" and sid == "lantern":
        if not has("lens_in") or not has("wick_in"):
            say("t", "not_ready")
        elif not has("valve_open"):
            say("t", "no_fuel")
        else:
            win()
    elif item == "nail" and sid == "ivo":
        start_talk("i")
        choose(["q_nail", "i_confess", ""])
    elif sid == "odran" or sid == "maud" or sid == "fen" or sid == "ivo":
        say("t", "give_no")
    else:
        say("t", "nope")


def combine(a, b):
    global held
    for c in COMBOS:
        if (c[0] == a and c[1] == b) or (c[0] == b and c[1] == a):
            r = c[2]
            if r == "fill":
                swap_item("lamp", "lamp_oil")
                setf("lamp_filled")
                say("t", "lamp_filled")
                oil_check()
            elif r == "light":
                take("matches")
                swap_item("lamp_oil", "lamp_lit")
                burst(160, 60, 10, 12)
                say("t", "lamp_lit")
                sfx(520, 0.2, "triangle")
            elif r == "wick":
                take("sailcloth")
                swap_item("twine", "wick")
                say("t", "made_wick")
            else:
                say("t", r)
            held = ""
            return
    held = ""
    say("t", "no_combine")


def act(i, v, item):
    global acts
    s = spots[i]
    sid = s[0]
    acts += 1
    if s[6] == 2 and item == "":
        e = EXITS[sid]
        go_scene(e[0], e[1])
    elif item != "":
        use_item(item, sid)
    elif v == 0:
        look(sid)
    elif v == 2:
        if s[6] == 1:
            start_talk(WHO[sid])
        else:
            say("t", "no_talk")
    else:
        use(sid)
    if state != "end":
        autosave()


# ---------------------------------------------------------------- talking
def cond_ok(c):
    if c == "":
        return True
    for part in c.split(","):
        if part.startswith("!"):
            if has(part.split("!")[1]):
                return False
        elif part.startswith("@"):
            if not part.split("@")[1] in inv:
                return False
        elif not has(part):
            return False
    return True


def start_talk(who):
    global state, talk_with, opts
    state = "talk"
    talk_with = who
    opts = []
    if has("met_" + who):
        node = who + "_again"
    else:
        setf("met_" + who)
        node = who + "_hi"
    for line in DLG[node]:
        say(line[0], line[1])


def show_opts():
    global opts, opt_hover
    opts = []
    for a in ASK[talk_with]:
        if cond_ok(a[2]):
            opts.append(a)
    opt_hover = 0


def node_effect(node):
    global inv
    if node == "o_key":
        setf("got_key")
        give("key")
    elif node == "m_oil":
        setf("want_bait")
    elif node == "m_knife_yes":
        setf("got_knife")
        give("knife")
    elif node == "m_saw":
        setf("smugglers")
    elif node == "f_saw":
        setf("fen_told")
    elif node == "i_confess":
        setf("confessed")
        take("nail")
        give("crowbar")


def choose(a):
    global opts, after
    opts = []
    say("t", a[0])
    for line in DLG[a[1]]:
        say(line[0], line[1])
    node_effect(a[1])
    if a[0] == "q_bye":
        after = "bye"
    autosave()


def hint_key():
    if not has("got_key"):
        return "hint_key"
    if not has("lamp_taken"):
        return "hint_lamp"
    if not has("lamp_filled"):
        if "oil" in inv:
            return "hint_fill"
        if "worms" in inv:
            return "hint_trade"
        if "trowel" in inv:
            return "hint_dig"
        return "hint_trowel"
    if not "lamp_lit" in inv:
        if "matches" in inv:
            return "hint_light"
        if "matches_wet" in inv:
            return "hint_dry"
        return "hint_drawer"
    if not has("unlocked"):
        return "hint_door"
    if not has("climbed"):
        return "hint_climb"
    if not has("nail_taken"):
        return "hint_nail"
    if not has("confessed"):
        if has("fen_told"):
            return "hint_ivo"
        return "hint_fen"
    if not has("got_knife"):
        return "hint_knife"
    if not has("rope_taken"):
        return "hint_rope"
    if not has("rope_tied"):
        return "hint_ring"
    if not has("lens_taken"):
        return "hint_crate"
    if not has("wick_in") and not "wick" in inv:
        if not "sailcloth" in inv:
            return "hint_sail"
        return "hint_wick"
    if not has("valve_open"):
        return "hint_valve"
    if not has("lens_in") or not has("wick_in"):
        return "hint_fit"
    return "hint_lightit"


def ask_hint():
    global hints
    if len(queue) > 0 or state != "play":
        return
    hints += 1
    say("t", hint_key())
    sfx(740, 0.06, "sine")


def win():
    global state, end_t, best, wins, flash
    state = "end"
    end_t = 0
    flash = 30
    secs = ticks // 60
    wins += 1
    save("wins", wins)
    if best == 0 or secs < best:
        best = secs
        save("best", best)
    save("game", 0)
    sfx(392, 0.3, "triangle")
    sfx(523, 0.3, "triangle")
    sfx(784, 0.6, "triangle")


# ---------------------------------------------------------------- input
def click_panel(x, y):
    global verb, held
    for i in range(3):
        if x >= 2 and x < 68 and y >= 142 + i * 12 and y < 153 + i * 12:
            verb = i
            held = ""
            sfx(500, 0.03, "square")
            return
    if x >= 236 and x < 316 and y >= 142 and y < 156:
        ask_hint()
        return
    for i in range(len(inv)):
        sx = 74 + (i % 8) * 19
        sy = 143 + (i // 8) * 19
        if x >= sx and x < sx + 18 and y >= sy and y < sy + 18:
            item = inv[i]
            if held != "" and held != item:
                combine(held, item)
                autosave()
            elif held == item:
                held = ""
            elif verb == 0:
                say("t", "x_" + item)
            else:
                held = item
                verb = 1
                sfx(600, 0.03, "square")
            return


def click_view(x, y):
    global tx, pending, walking
    i = spot_at(x, y)
    if i >= 0:
        tx = spots[i][5]
        pending = [i, verb, held]
    else:
        tx = x
        pending = None
    if tx < MIN_X[scene]:
        tx = MIN_X[scene]
    if tx > MAX_X[scene]:
        tx = MAX_X[scene]
    walking = True


def pointer():
    # the mouse, or the arrow keys moving the same pointer
    global cur_x, cur_y, last_mx, last_my
    mx = mouse_x()
    my = mouse_y()
    if mx != last_mx or my != last_my:
        cur_x = mx
        cur_y = my
        last_mx = mx
        last_my = my
    sp = 2
    if tick % 2 == 0:
        sp = 3
    if btn(LEFT):
        cur_x = max(0, cur_x - sp)
    if btn(RIGHT):
        cur_x = min(319, cur_x + sp)
    if btn(UP):
        cur_y = max(0, cur_y - sp)
    if btn(DOWN):
        cur_y = min(179, cur_y + sp)
    return mouse_btnp(0) or btnp(A)


def next_spot():
    global cur_x, cur_y
    if len(spots) == 0:
        return
    i = (spot_at(cur_x, cur_y) + 1) % len(spots)
    cur_x = spots[i][1] + spots[i][3] // 2
    cur_y = spots[i][2] + spots[i][4] // 2


def advance_text():
    # a click on a line still being typed shows all of it; otherwise the next line comes
    global typed, state, after
    if typed < len(tr(queue[0][1])):
        typed = 200
        return
    queue.pop(0)
    typed = 0
    if len(queue) == 0:
        if state == "talk":
            if after == "bye":
                after = ""
                state = "play"
            else:
                show_opts()


def update_title(clicked):
    global menu, has_save
    has_save = load("game", 0) != 0
    n = 1
    if has_save:
        n = 2
    if btnp(UP) or btnp(DOWN):
        menu = (menu + 1) % n
    if menu >= n:
        menu = 0
    go = btnp(A) or btnp(START)
    if mouse_btnp(0):
        for i in range(n):
            if cur_y >= 115 + i * 14 and cur_y < 127 + i * 14 and cur_x >= 100 and cur_x < 220:
                menu = i
                go = True
    if go:
        if has_save and menu == 0:
            continue_game()
        else:
            new_game()


def update():
    global scene_t, tick, shake, flash, px, walking, face, pending, ticks, verb, held, opt_hover, state, end_t, menu
    tick += 1
    if scene_t > 0:
        scene_t -= 1
    if shake > 0:
        shake -= 1
    if flash > 0:
        flash -= 1
    for p in parts:
        p.x += p.vx
        p.y += p.vy
        p.vy += 0.12
        p.t -= 1
    i = len(parts) - 1
    while i >= 0:
        if parts[i].t <= 0:
            parts.pop(i)
        i -= 1
    clicked = pointer()
    if state == "title":
        update_title(clicked)
        return
    if state == "end":
        end_t += 1
        if end_t % 20 == 0 and end_t < 400:
            burst(160, 70, 10, 3)
        if end_t > 240 and clicked:
            state = "title"
            menu = 0
        return
    ticks += 1
    if len(queue) > 0:
        typed_step()
        if clicked:
            advance_text()
        return
    if state == "fell":
        state = "play"
        if scene == 4:
            go_scene(2, 156)
        else:
            go_scene(6, 120)
        autosave()
        return
    if state == "talk":
        opt_hover = -1
        for k in range(len(opts)):
            if cur_y >= PANEL_Y + 1 + k * 8 and cur_y < PANEL_Y + 9 + k * 8:
                opt_hover = k
        if clicked and opt_hover >= 0:
            choose(opts[opt_hover])
        return
    if btnp(B):
        verb = (verb + 1) % 3
        held = ""
    if btnp(C):
        ask_hint()
    if btnp(D):
        next_spot()
    if walking:
        if abs(tx - px) <= 2:
            px = tx
            walking = False
            if pending is not None:
                p = pending
                pending = None
                act(p[0], p[1], p[2])
                held = ""
        else:
            if tx > px:
                px += 2
                face = False
            else:
                px -= 2
                face = True
    if clicked:
        if cur_y < VIEW_H:
            click_view(cur_x, cur_y)
        elif cur_y >= PANEL_Y:
            click_panel(cur_x, cur_y)


def typed_step():
    global typed
    if typed < 200:
        typed += 2


# ---------------------------------------------------------------- drawing
def tiles(t, x0, y0, w, h):
    for y in range(y0, y0 + h, 16):
        for x in range(x0, x0 + w, 16):
            spr(t, x, y)


def sky(top, bottom):
    rectfill(0, 0, 320, 40, top)
    rectfill(0, 40, 320, 40, 37)
    rectfill(0, 80, 320, 30, bottom)


def draw_fog(y0, y1, c):
    for k in range(7):
        fx = (k * 61 + tick // (3 + k % 3)) % 400 - 40
        fy = y0 + (k * 37) % (y1 - y0)
        circfill(fx, fy, 14 + k % 3 * 6, c)
        circfill(fx + 18, fy + 4, 10 + k % 2 * 5, c)


def draw_cottage():
    tiles(PLASTER, 0, 0, 320, 96)
    rectfill(0, 0, 320, 6, 40)
    for x in range(0, 320, 64):
        rectfill(x + 20, 0, 6, 10, 41)
    rectfill(0, 72, 320, 28, 41)
    for x in range(0, 320, 10):
        line(x, 74, x, 99, 40)
    rectfill(0, 70, 320, 3, 42)
    tiles(PLANK, 0, 100, 320, 32)
    rectfill(130, 112, 90, 14, 53)
    rectfill(134, 114, 82, 10, 54)
    spr(56, 16, 106, False, 2, 1)
    spr(46, 96, 90, False, 1, 2)
    if (tick // 6) % 3 == 0:
        pset(104, 107, 10)
    if has("lamp_taken"):
        spr(SHELF, 142, 56)
    else:
        spr(SHELF_LAMP, 142, 56)
    spr(58, 180, 104, False, 2, 1)
    spr(WINDOW, 236, 44)
    spr(WINDOW, 60, 44)
    spr(45, 286, 90, False, 1, 2)


def draw_yard():
    sky(36, 38)
    draw_fog(20, 80, 38)
    rectfill(0, 30, 62, 74, 35)
    tiles(STONE, 0, 32, 64, 72)
    for y in range(0, 32):
        rectfill(0, 30 - y, 70 - y * 2, 1, 53)
    spr(45, 30, 72, False, 1, 2)
    spr(WINDOW, 8, 50)
    spr(66, 88, 72, False, 2, 2)
    tiles(GRASS, 0, 104, 320, 32)
    tiles(SOIL, 150, 102, 64, 16)
    if has("worms_taken"):
        rectfill(176, 106, 10, 4, 16)
    spr(82, 236, 88)
    rectfill(110, 120, 210, 8, 42)


def draw_village():
    sky(36, 38)
    draw_fog(10, 70, 38)
    rectfill(10, 44, 70, 60, 41)
    for y in range(0, 22):
        rectfill(10 + y, 44 - y, 70 - y * 2, 1, 54)
    spr(WINDOW, 24, 64)
    spr(WINDOW, 52, 64)
    rectfill(138, 58, 36, 46, 47)
    rectfill(146, 50, 20, 54, 46)
    rectfill(150, 40, 12, 64, 42)
    rectfill(206, 40, 84, 64, 35)
    tiles(STONE, 208, 48, 80, 56)
    for y in range(0, 20):
        rectfill(204 + y, 40 - y, 88 - y * 2, 1, 33)
    spr(85, 226, 52)
    spr(45, 256, 72, False, 1, 2)
    spr(WINDOW, 214, 70)
    tiles(COBBLE, 0, 104, 320, 32)
    sspr(112, 112, 16, 16, 88, 94, 24, 24)
    spr(84, 184, 88)
    spr(43, 60, 90, False, 1, 2)
    spr(44, 240, 90, True, 1, 2)


def draw_jetty():
    sky(36, 37)
    draw_fog(20, 90, 38)
    tiles(WATER, 0, 96, 320, 48)
    for x in range(0, 320, 40):
        line(x + (tick // 4) % 40, 100, x + 10 + (tick // 4) % 40, 100, 50)
    spr(60, 196, 114, False, 3, 1)
    tiles(JETTY, 0, 118, 180, 16)
    rectfill(160, 106, 4, 14, 41)
    if not has("rope_taken"):
        line(164, 108, 198, 118, 57)
        line(164, 109, 198, 119, 42)
    spr(47, 120, 86, False, 1, 2)
    if has("sail_cut"):
        rectfill(124, 96, 6, 8, 36)
    rectfill(258, 96, 2, 26, 41)
    rectfill(282, 96, 2, 26, 41)
    spr(39, 264, 98)
    tiles(JETTY, 250, 118, 70, 16)
    spr(42, 60, 90, False, 1, 2)


def draw_cliff():
    sky(36, 37)
    tiles(WATER, 240, 110, 80, 32)
    draw_fog(30, 100, 38)
    tiles(ROCK, 0, 104, 256, 32)
    tiles(ROCK, 0, 56, 150, 48)
    for y in range(0, 24):
        rectfill(150, 56 + y * 2, 40 - y, 2, 35)
    rectfill(100, 52, 48, 6, 34)
    spr(38, 116, 40)
    gx = (tick // 2) % 360 - 20
    spr(81, gx, 20 + int(math.sin(tick / 20) * 6))
    spr(37, 222, 104)
    if has("rope_tied"):
        line(230, 112, 256, 112, 57)
        for y in range(112, 130, 16):
            spr(83, 252, y)
    rectfill(256, 104, 2, 26, 34)


def draw_cave():
    tiles(CAVE, 0, 0, 320, 112)
    for y in range(0, 100, 4):
        line(30 + y // 6, y, 54 + y // 5, y, 33)
    tiles(SAND, 0, 112, 320, 32)
    for y in range(0, 112, 16):
        spr(83, 34, y)
    rectfill(96, 118, 64, 8, 49)
    rectfill(100, 119, 56, 2, 50)
    spr(33, 200, 104)
    if has("lens_taken"):
        rectfill(202, 104, 12, 3, 16)
    spr(34, 236, 106)


def draw_base():
    sky(36, 38)
    draw_fog(10, 90, 38)
    for y in range(0, 104, 2):
        w = 44 + y // 3
        c = 7
        if (y // 18) % 2 == 1:
            c = 54
        rectfill(160 - w // 2, y, w, 2, c)
    rectfill(140, 0, 40, 10, 34)
    rectfill(142, 2, 36, 6, 49)
    tiles(GRASS, 0, 104, 320, 32)
    spr(64, 30, 72, False, 2, 2)
    line(62, 98, 70, 98, 35)
    spr(36, 68, 90)
    line(84, 98, 150, 98, 35)
    spr(45, 152, 72, False, 1, 2)
    if has("unlocked"):
        rectfill(154, 74, 12, 30, 0)


def draw_stair():
    tiles(BRICK, 0, 0, 320, 122)
    for k in range(9):
        x = 20 + k * 30
        y = 112 - k * 12
        rectfill(x, y, 36, 6, 41)
        rectfill(x, y, 36, 1, 42)
        rectfill(x, y + 6, 36, 2, 40)
    rectfill(272, 0, 48, 6, 40)
    spr(WINDOW, 150, 40)
    tiles(PLANK, 0, 122, 320, 16)
    circfill(px + 8, FEET - 22, 3, 10)


def draw_lantern():
    rectfill(0, 0, 320, 122, 48)
    for x in range(0, 320, 40):
        rectfill(x + 4, 6, 34, 100, 37)
    draw_fog(10, 100, 38)
    for x in range(0, 321, 40):
        rectfill(x, 0, 4, 110, 33)
    rectfill(0, 0, 320, 6, 33)
    rectfill(0, 104, 320, 6, 33)
    for x in range(0, 320, 8):
        rectfill(x, 98, 2, 6, 34)
    rectfill(0, 110, 320, 20, 35)
    for x in range(0, 320, 16):
        line(x, 110, x, 129, 34)
    rectfill(2, 112, 22, 8, 0)
    if has("lit"):
        sspr(96, 128, 32, 32, 128, 42, 64, 64)
    else:
        sspr(64, 128, 32, 32, 128, 42, 64, 64)
    if has("lens_in"):
        circfill(160, 70, 6, 51)
    if has("wick_in"):
        rectfill(158, 78, 4, 6, 39)
    if not has("nail_taken"):
        spr(30, 226, 112)


def draw_scene():
    if scene == 0:
        draw_cottage()
    elif scene == 1:
        draw_yard()
    elif scene == 2:
        draw_village()
    elif scene == 3:
        draw_jetty()
    elif scene == 4:
        draw_cliff()
    elif scene == 5:
        draw_cave()
    elif scene == 6:
        draw_base()
    elif scene == 7:
        draw_stair()
    else:
        draw_lantern()


def draw_player():
    f = 40
    if walking and (tick // 6) % 2 == 1:
        f = 41
    spr(f, px - 8, FEET - 32, face, 1, 2)
    if "lamp_lit" in inv and not OUTSIDE[scene]:
        circfill(px + 6, FEET - 13, 2, 10)


def box(x, y, w, h):
    rectfill(x, y, w, h, 17)
    rect(x, y, w, h, 13)
    rect(x + 1, y + 1, w - 2, h - 2, 1)


def draw_says():
    q = queue[0]
    who = q[0]
    lines = wrap(tr(q[1]), 31)
    h = len(lines) * 10 + 22
    if h < 44:
        h = 44
    box(4, 4, 312, h)
    sspr((HEAD[who] % 8) * 16, (HEAD[who] // 8) * 16, 16, 16, 10, 10, 32, 32)
    rect(9, 9, 34, 34, 13)
    text(tr(NAME[who]), 50, 9, 10)
    shown = typed
    for k in range(len(lines)):
        w = text(lines[k], 50, 21 + k * 10, 7)
        if shown < len(lines[k]):
            rectfill(50 + shown * 8, 21 + k * 10, w - shown * 8 + 2, 9, 17)
        shown -= len(lines[k])
        if shown < 0:
            shown = 0
    if typed >= 200 and (tick // 20) % 2 == 0:
        text(">", 304, h - 6, 10)


def sentence():
    s = tr(VERBS[verb] + "_s")
    if held != "":
        s = tr("v_use_s") + " " + tr("i_" + held) + " " + tr("on")
    if hover >= 0:
        s = s + " " + tr("h_" + spots[hover][0])
    return s


def draw_panel():
    global hover
    rectfill(0, VIEW_H, 320, 50, 0)
    rectfill(0, PANEL_Y - 1, 320, 1, 13)
    hover = -1
    if cur_y < VIEW_H:
        hover = spot_at(cur_x, cur_y)
    if state == "talk" and len(queue) == 0:
        for k in range(len(opts)):
            c = 6
            if k == opt_hover:
                c = 10
                text(">", 4, PANEL_Y + 1 + k * 8, 10)
            text(tr(opts[k][0]), 14, PANEL_Y + 1 + k * 8, c)
        return
    s = sentence()
    for i in range(len(inv)):
        sx = 74 + (i % 8) * 19
        sy = 143 + (i // 8) * 19
        if cur_x >= sx and cur_x < sx + 18 and cur_y >= sy and cur_y < sy + 18:
            s = tr("i_" + inv[i])
            if held != "" and held != inv[i]:
                s = tr("v_use_s") + " " + tr("i_" + held) + " " + tr("with") + " " + tr("i_" + inv[i])
    text(s, 4, VIEW_H + 1, 7)
    if scene_t > 0:
        n = tr(SCENES[scene])
        rectfill(316 - len(n) * 8 - 4, 2, len(n) * 8 + 6, 11, 0)
        text(n, 316 - len(n) * 8, 4, 58)
    for i in range(3):
        c = 1
        tc = 6
        if verb == i and held == "":
            c = 28
            tc = 7
        rectfill(2, 142 + i * 12, 66, 11, c)
        text(tr(VERBS[i]), 6, 144 + i * 12, tc)
    for i in range(16):
        sx = 74 + (i % 8) * 19
        sy = 143 + (i // 8) * 19
        rect(sx, sy, 18, 18, 1)
        if i < len(inv):
            if inv[i] == held:
                rectfill(sx + 1, sy + 1, 16, 16, 28)
            spr(ITEM_SPR[inv[i]], sx + 1, sy + 1)
    rectfill(236, 142, 80, 14, 53)
    text(tr("hint"), 242, 145, 7)
    text(tr("hints") + " " + str(hints), 236, 160, 13)
    m = ticks // 3600
    sec = (ticks // 60) % 60
    tm = str(m) + ":"
    if sec < 10:
        tm = tm + "0"
    text(tm + str(sec), 236, 170, 13)


def draw_cursor():
    c = CURSOR
    if hover >= 0 and state == "play":
        c = CURSOR_HOT
    if held != "" and state == "play":
        spr(ITEM_SPR[held], cur_x + 4, cur_y + 6)
    spr(c, cur_x, cur_y)


def draw_parts():
    for p in parts:
        pset(p.x, p.y, p.c)


def draw_title():
    cls(48)
    for i in range(40):
        pset((i * 73) % 320, (i * 29) % 70, 13)
    circfill(250, 30, 12, 37)
    circfill(254, 27, 11, 48)
    rectfill(0, 110, 320, 70, 49)
    for x in range(0, 320, 24):
        line(x + (tick // 3) % 24, 116 + (x // 24) % 3 * 6, x + 10 + (tick // 3) % 24, 116 + (x // 24) % 3 * 6, 50)
    for y in range(0, 22):
        rectfill(30 + y * 2, 110 - y, 160 - y * 4, 1, 33)
    for y in range(0, 60, 2):
        w = 10 + y // 4
        c = 39
        if (y // 12) % 2 == 1:
            c = 53
        rectfill(84 - w // 2, 30 + y, w, 2, c)
    rectfill(76, 20, 16, 10, 34)
    rectfill(78, 22, 12, 6, 17)
    draw_fog(60, 110, 35)
    t = tr("title")
    text(t, 160 - len(t) * 4 + 1, 41, 0)
    text(t, 160 - len(t) * 4, 40, 58)
    s = tr("tagline")
    text(s, 160 - len(s) * 4, 56, 39)
    n = 1
    if has_save:
        n = 2
    for i in range(n):
        k = "new_game"
        if has_save and i == 0:
            k = "continue"
        c = 6
        if i == menu:
            c = 10
            rectfill(100, 115 + i * 14, 120, 12, 1)
        text(tr(k), 160 - len(tr(k)) * 4, 117 + i * 14, c)
    if wins > 0:
        b = tr("best") + " " + str(best // 60) + ":"
        if best % 60 < 10:
            b = b + "0"
        b = b + str(best % 60) + "  " + tr("wins") + " " + str(wins)
        text(b, 160 - len(b) * 4, 160, 13)
    k = tr("keys")
    text(k, 160 - len(k) * 4, 170, 5)
    spr(CURSOR, cur_x, cur_y)


def draw_end():
    cls(48)
    for i in range(30):
        pset((i * 97) % 320, (i * 41) % 90, 13)
    rectfill(0, 120, 320, 60, 49)
    for y in range(0, 90, 2):
        w = 14 + y // 4
        c = 39
        if (y // 16) % 2 == 1:
            c = 53
        rectfill(160 - w // 2, 40 + y, w, 2, c)
    rectfill(150, 26, 20, 14, 34)
    rectfill(152, 28, 16, 10, 59)
    a = end_t / 40
    for k in range(-6, 7):
        bx = 160 + math.cos(a + k * 0.02) * 260
        by = 33 + math.sin(a + k * 0.02) * 60
        line(160, 33, bx, by, 59)
        bx = 160 - math.cos(a + k * 0.02) * 260
        by = 33 - math.sin(a + k * 0.02) * 60
        line(160, 33, bx, by, 23)
    circfill(160, 33, 6, 10)
    circfill(160, 33, 3, 7)
    sx = 280 - end_t // 4
    rectfill(sx, 116, 22, 4, 16)
    line(sx + 10, 104, sx + 10, 116, 16)
    draw_parts()
    for k in range(3):
        if end_t > 60 + k * 50:
            s = tr("end" + str(k + 1))
            text(s, 160 - len(s) * 4, 130 + k * 10, 7)
    if end_t > 200:
        m = ticks // 3600
        sec = (ticks // 60) % 60
        s = tr("time") + " " + str(m) + ":"
        if sec < 10:
            s = s + "0"
        s = s + str(sec) + "   " + tr("hints") + " " + str(hints)
        text(s, 160 - len(s) * 4, 164, 10)
    if flash > 0:
        rectfill(0, 0, 320, 180, 7)


def draw():
    if state == "title":
        draw_title()
        return
    if state == "end":
        draw_end()
        return
    cls(0)
    draw_scene()
    draw_player()
    draw_parts()
    if state == "fell":
        for y in range(0, VIEW_H, 2):
            line(0, y, 319, y, 52)
    if shake > 0:
        for k in range(4):
            rectfill(0, random.randint(0, VIEW_H - 4), 320, random.randint(1, 3), 0)
    draw_panel()
    if len(queue) > 0:
        draw_says()
    draw_cursor()
