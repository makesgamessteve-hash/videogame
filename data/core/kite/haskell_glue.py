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
        if name == "Circle":
            circfill(s[1], s[2], s[3], s[4])
        elif name == "Box":
            rectfill(s[1], s[2], s[3], s[4], s[5])
        elif name == "Text":
            text(_hstr(s[1]), s[2], s[3], s[4])
        elif name == "Line":
            line(s[1], s[2], s[3], s[4], s[5])


def on_level_start(number):
    global hs_world
    if defined("hs_initial") and hs_world is None:
        hs_world = _hforce(hs_initial)
    if defined("hs_start"):
        _hs_effects(hs_start(number))


def update():
    global hs_world
    if defined("hs_step") and hs_world is not None and player is not None:
        inp = [_hcnames.index("Input"), btn(LEFT), btn(RIGHT), btn(UP), btn(DOWN), btn(A), btn(B),
               player.x / TILE, player.y / TILE]
        hs_world = _hforce(hs_step(inp, hs_world))


def draw():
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
