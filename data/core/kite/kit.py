# KITE Game Kit
# Every cartridge gets this kit. It knows about levels, the player, enemies,
# bosses, loot and upgrades. Your own code can use (and change) all of it.
# Written in KITE Python - read it to see how a real game engine works!

TILE = 16
SPRITE_SIZE = 16

game = obj()
game.started = False
game.level = None
game.level_number = 0
game.score = 0
game.message = ""
game.message_timer = 0
game.won = False
game.deaths = 0
game.collected = []
game.cam_x = 0
game.cam_y = 0
game.background = 1

things = []
player = None


def play(name, freq, dur, wave):
    # use the cart's own sound if it has one with this name
    if name in cart_get("sounds", {}):
        sfx(name)
    else:
        sfx(freq, dur, wave)


def same(a, b):
    return a == b


def say(text):
    game.message = text
    game.message_timer = 120


def cart_get(key, default):
    if not defined("_cart"):
        return default
    return _cart.get(key, default)


def thing_info(code):
    return cart_get("things", {}).get(code, None)


def tile_info(ch):
    return cart_get("tiles", {}).get(ch, None)


def tile_char(tx, ty):
    rows = game.level
    if ty < 0 or ty >= len(rows) or tx < 0 or tx >= len(rows[ty]):
        return "#"
    return rows[ty][tx]


def tile_is(tx, ty, prop):
    info = tile_info(tile_char(tx, ty))
    if info is None:
        return prop == "solid"
    return info.get(prop, False)


def solid_at(px, py):
    return tile_is(int(px // TILE), int(py // TILE), "solid")


def spawn(code, x, y):
    info = thing_info(code)
    if info is None:
        return None
    t = obj()
    t.code = code
    t.kind = info.get("type", "loot")
    t.name = info.get("name", code)
    t.sprite = info.get("sprite", 0)
    t.x = x
    t.y = y
    t.hp = info.get("hp", 1)
    t.max_hp = t.hp
    t.speed = info.get("speed", 1)
    t.power = info.get("power", 1)
    t.value = info.get("value", 1)
    t.facing = 1
    t.dir_x = 0
    t.dir_y = 1
    t.hurt_timer = 0
    t.alive = True
    t.wander = 0
    t.anim = info.get("anim", None)
    things.append(t)
    return t


def sprite_of(t):
    # animated things cycle through the frames listed in the cart's "anims"
    if t.anim is None:
        return t.sprite
    a = cart_get("anims", {}).get(t.anim, None)
    if a is None or len(a["frames"]) == 0:
        return t.sprite
    frames = a["frames"]
    return frames[int(time() * a.get("fps", 4)) % len(frames)]


def start_level(number):
    global player, things
    levels = cart_get("levels", [])
    if number >= len(levels):
        game.won = True
        say("You won! Thanks for playing!")
        return
    data = _levels[levels[number]]
    rows = data["rows"]
    game.level = []
    game.level_number = number
    things = []
    player = None
    for ty in range(len(rows)):
        row = rows[ty]
        clean = ""
        for tx in range(len(row)):
            ch = row[tx]
            info = thing_info(ch)
            if info is None:
                clean = clean + ch
            else:
                clean = clean + data.get("floor", ".")
                t = spawn(ch, tx * TILE, ty * TILE)
                if t.kind == "player":
                    player = t
        game.level.append(clean)
    if player is None:
        player = spawn_default_player()
    # bonuses from the backpack you carry between games (set from outside the cart)
    if defined("_bonus_hp"):
        player.max_hp += int(_bonus_hp)
        player.hp = player.max_hp
    if defined("_bonus_speed"):
        player.speed += _bonus_speed
    if defined("_bonus_power"):
        player.power += _bonus_power
    say(data.get("title", "Level " + str(number + 1)))
    if defined("on_level_start"):
        on_level_start(number)


def spawn_default_player():
    t = obj()
    t.code = "@"
    t.kind = "player"
    t.name = "You"
    t.sprite = 0
    t.x = TILE
    t.y = TILE
    t.hp = 3
    t.max_hp = 3
    t.speed = 1
    t.power = 1
    t.value = 0
    t.facing = 1
    t.dir_x = 0
    t.dir_y = 1
    t.hurt_timer = 0
    t.alive = True
    t.wander = 0
    t.anim = None
    things.append(t)
    return t


def blocked(x, y):
    # the box we check is a little smaller than a tile so you can slip through gaps
    return solid_at(x + 2, y + 2) or solid_at(x + 13, y + 2) or solid_at(x + 2, y + 13) or solid_at(x + 13, y + 13)


def move(t, dx, dy):
    if dx != 0 and not blocked(t.x + dx, t.y):
        t.x += dx
    if dy != 0 and not blocked(t.x, t.y + dy):
        t.y += dy


def near(a, b, dist):
    return abs(a.x - b.x) < dist and abs(a.y - b.y) < dist


def hurt(t, amount):
    if t.hurt_timer > 0 or not t.alive:
        return
    t.hp -= amount
    t.hurt_timer = 30
    if t is player:
        play("hurt", 180, 0.1, "square")
    else:
        play("hit", 220, 0.08, "square")
    if t.hp <= 0:
        t.alive = False
        if t.kind == "boss":
            say(t.name + " is defeated!")
            game.score += 50
        elif t.kind == "enemy":
            game.score += 5
        if t is not player and defined("on_defeat"):
            on_defeat(t)


def collect(t):
    t.alive = False
    if t.kind == "loot":
        game.score += t.value
        play("coin", 880, 0.06, "square")
    else:
        stat = thing_info(t.code).get("stat", "speed")
        amount = thing_info(t.code).get("amount", 1)
        if stat == "hp":
            player.max_hp += amount
            player.hp = player.max_hp
        elif stat == "power":
            player.power += amount
        else:
            player.speed += amount
        game.collected.append([t.name, stat, amount])
        say("Got " + t.name + "!")
        play("powerup", 660, 0.2, "triangle")
    if defined("on_collect"):
        on_collect(t)


def boss_alive():
    for t in things:
        if t.kind == "boss" and t.alive:
            return True
    return False


def chase(e, speed):
    # step toward the player
    dx = player.x - e.x
    dy = player.y - e.y
    sx = 0
    sy = 0
    if dx > 2:
        sx = speed
    if dx < -2:
        sx = -speed
    if dy > 2:
        sy = speed
    if dy < -2:
        sy = -speed
    move(e, sx, sy)


def wander(e, speed):
    # stroll in a random direction, changing it every second
    e.wander -= 1
    if e.wander <= 0:
        e.wander = 60
        e.dir_x = choice([-1, 0, 1])
        e.dir_y = choice([-1, 0, 1])
    move(e, e.dir_x * speed, e.dir_y * speed)


def distance(a, b):
    return abs(a.x - b.x) + abs(a.y - b.y)


def think(e):
    # default enemy brain: chase the player when close, otherwise wander
    if defined("enemy_think"):
        enemy_think(e)
        return
    if distance(e, player) < 96:
        chase(e, e.speed)
    else:
        wander(e, e.speed * 0.5)


def update_player():
    sx = 0
    sy = 0
    if defined("_move_x"):
        # analog movement and aiming from the first-person view
        sx = _move_x * player.speed
        sy = _move_y * player.speed
        player.dir_x = _face_x
        player.dir_y = _face_y
        if _face_x < 0:
            player.facing = -1
        else:
            player.facing = 1
    else:
        if btn(LEFT):
            sx = -player.speed
            player.facing = -1
        if btn(RIGHT):
            sx = player.speed
            player.facing = 1
        if btn(UP):
            sy = -player.speed
        if btn(DOWN):
            sy = player.speed
        if sx != 0 or sy != 0:
            player.dir_x = 0
            player.dir_y = 0
            if sx > 0:
                player.dir_x = 1
            if sx < 0:
                player.dir_x = -1
            if sy > 0:
                player.dir_y = 1
            if sy < 0:
                player.dir_y = -1
    move(player, sx, sy)
    if btnp(A):
        play("swing", 330, 0.05, "noise")
        hx = player.x + player.dir_x * 14
        hy = player.y + player.dir_y * 14
        for t in things:
            if t.alive and (t.kind == "enemy" or t.kind == "boss") and abs(t.x - hx) < 16 and abs(t.y - hy) < 16:
                hurt(t, player.power)
                move(t, player.dir_x * 8, player.dir_y * 8)


def _kit_update():
    if not game.started:
        if len(cart_get("levels", [])) == 0:
            return
        game.started = True
        if cart_get("music", "") != "":
            music(cart_get("music", ""))
        first = 0
        if defined("_start_level"):
            first = _start_level
        start_level(first)
    if game.won or game.level is None:
        return
    update_player()
    for t in things:
        if t.hurt_timer > 0:
            t.hurt_timer -= 1
        if not t.alive or t is player:
            continue
        if t.kind == "enemy" or t.kind == "boss":
            think(t)
            if near(t, player, 12):
                hurt(player, t.power)
        elif near(t, player, 12):
            collect(t)
    if player.hp <= 0:
        game.deaths += 1
        say("Ouch! Try again.")
        player.hp = player.max_hp
        start_level(game.level_number)
        return
    if tile_is(int((player.x + 8) // TILE), int((player.y + 8) // TILE), "exit"):
        if boss_alive():
            if game.message_timer <= 0:
                say("Defeat the boss first!")
        else:
            start_level(game.level_number + 1)
    game.cam_x = max(0, player.x - SCREEN_W // 2 + 8)
    game.cam_y = max(0, player.y - SCREEN_H // 2 + 8)
    if game.message_timer > 0:
        game.message_timer -= 1


def draw_hud():
    for i in range(player.max_hp):
        c = 8
        if i >= player.hp:
            c = 5
        circfill(6 + i * 9, 6, 3, c)
    text(str(game.score), SCREEN_W - 8 * len(str(game.score)) - 2, 2, 10)
    if game.message_timer > 0:
        w = len(game.message) * 8
        rectfill(SCREEN_W // 2 - w // 2 - 2, SCREEN_H - 14, w + 4, 11, 0)
        text(game.message, SCREEN_W // 2 - w // 2, SCREEN_H - 12, 7)


def _kit_draw():
    if game.level is None:
        if game.won:
            cls(1)
            text(game.message, 8, 60, 10)
        return
    cls(game.background)
    cx = int(game.cam_x)
    cy = int(game.cam_y)
    first_x = cx // TILE
    first_y = cy // TILE
    for ty in range(first_y, first_y + SCREEN_H // TILE + 2):
        for tx in range(first_x, first_x + SCREEN_W // TILE + 2):
            info = tile_info(tile_char(tx, ty))
            if info is not None:
                spr(info.get("sprite", 0), tx * TILE - cx, ty * TILE - cy)
    for t in things:
        if t.alive and (t.hurt_timer // 4) % 2 == 0:
            spr(sprite_of(t), t.x - cx, t.y - cy, t.facing < 0)
    if game.won:
        rectfill(20, 50, SCREEN_W - 40, 30, 1)
        text("YOU WIN!", SCREEN_W // 2 - 32, 56, 10)
        text("Score " + str(game.score), SCREEN_W // 2 - 32, 66, 7)
        return
    draw_hud()
