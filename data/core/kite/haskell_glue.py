# Connects a KITE Haskell cartridge to the Game Kit. Haskell games are pure functions:
# they get plain values (level number, distances, names, buttons) and give back
# effects, moves and shapes, which this glue turns into Game Kit calls.

hs_world = None


def _hs_name(v):
    return _hcnames[v[0]]


def _hs_effects(effects):
    for e in _hlist(effects):
        name = _hs_name(e)
        if name == "Say":
            say(_hstr(e[1]))
        elif name == "SetSpeed":
            player.speed = e[1]
        elif name == "SetHearts":
            player.max_hp = e[1]
            player.hp = e[1]
        elif name == "Background":
            game.background = e[1]
        elif name == "AddScore":
            game.score += e[1]
        elif name == "Spawn":
            spawn(_hstr(e[1]), e[2] * TILE, e[3] * TILE)


def _hs_draw(shapes):
    for s in _hlist(shapes):
        name = _hs_name(s)
        if name == "Sprite":  # the most common shape first
            spr(s[1], s[2], s[3])
        elif name == "Strip":
            # a row of sprites 16 pixels apart, like a row of a map; negative numbers and ones off the screen are skipped
            x = s[2]
            for n in _hlist(s[1]):
                if n >= 0 and x > -16 and x < 320:
                    spr(n, x, s[3])
                x += 16
        elif name == "Circle":
            circfill(s[1], s[2], s[3], s[4])
        elif name == "Box":
            rectfill(s[1], s[2], s[3], s[4], s[5])
        elif name == "Text":
            text(_hstr(s[1]), s[2], s[3], s[4])
        elif name == "Line":
            line(s[1], s[2], s[3], s[4], s[5])
        elif name == "Flip":
            spr(s[1], s[2], s[3], True)
        elif name == "Big":
            spr(s[1], s[2], s[3], False, s[4], s[4])
        elif name == "Fill":
            cls(s[1])
        elif name == "Frame":
            rect(s[1], s[2], s[3], s[4], s[5])
        elif name == "Point":
            pset(s[1], s[2], s[3])
        elif name == "Ring":
            circ(s[1], s[2], s[3], s[4])
        elif name == "Gore":
            if GORE:                     # blood only while the player allows it
                spr(s[1], s[2], s[3])
        elif name == "Label":
            # the cart's text for this key in the player's language, then the extra part
            text(tr(_hstr(s[1])) + _hstr(s[2]), s[3], s[4], s[5])
        elif name == "Phrase":
            # parts in a row: "@key" is the cart's text for key, anything else is shown as it is
            words = ""
            for part in _hlist(s[1]):
                p = _hstr(part)
                words = words + (tr(p.split("@")[1]) if p.startswith("@") else p)
            text(words, s[2], s[3], s[4])
        elif name == "Tone":
            # a sound: frequency, length in hundredths of a second, wave (sine square saw triangle noise)
            sfx(s[1], s[2] / 100, ["sine", "square", "saw", "triangle", "noise"][s[3] % 5])


def on_level_start(number):
    global hs_world
    if defined("hs_initial") and hs_world is None:
        hs_world = _hforce(hs_initial)
    if defined("hs_start"):
        _hs_effects(hs_start(number))


app_world = None


def _hs_pad():
    held = []
    pressed = []
    for i in range(9):
        held.append(btn(i))
        pressed.append(btnp(i))
    return [_hcnames.index("Pad"), _hl(held), _hl(pressed), mouse_x(), mouse_y(), mouse_btnp(0)]


def _app_update():
    # KITE-32 Haskell apps: the world is a pure value; each frame it steps with the pad
    global app_world
    if app_world is None:
        app_world = _hforce(hs_appStart(load("best", 0)))
    app_world = _hforce(hs_appStep(_hs_pad(), app_world))
    if defined("hs_appBest"):
        b = _hforce(hs_appBest(app_world))
        if b > load("best", 0):
            save("best", b)


def update():
    global hs_world
    if defined("hs_appStep"):
        _app_update()
        return
    if defined("hs_step") and hs_world is not None and player is not None:
        inp = [_hcnames.index("Input"), btn(LEFT), btn(RIGHT), btn(UP), btn(DOWN), btn(A), btn(B),
               player.x / TILE, player.y / TILE]
        hs_world = _hforce(hs_step(inp, hs_world))


def draw():
    if defined("hs_appDraw") and app_world is not None:
        _hs_draw(hs_appDraw(app_world))
        return
    if defined("hs_view") and hs_world is not None:
        _hs_draw(hs_view(hs_world))
    if defined("hs_picture"):
        _hs_draw(hs_picture(frame()))


def enemy_think(e):
    if not defined("hs_enemy"):
        if distance(e, player) < 96:
            chase(e, e.speed)
        else:
            wander(e, e.speed * 0.5)
        return
    mv = _hforce(hs_enemy(distance(e, player) / TILE))
    name = _hs_name(mv)
    if name == "Chase":
        chase(e, mv[1])
    elif name == "Wander":
        wander(e, mv[1])


def on_collect(t):
    if defined("hs_collect"):
        _hs_effects(hs_collect(_hs(t.name)))


def on_defeat(t):
    if defined("hs_defeat"):
        _hs_effects(hs_defeat(_hs(t.name)))
