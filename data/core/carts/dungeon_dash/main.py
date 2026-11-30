# Dungeon Dash - built from the KITE sample library.
# Ghosts here are sneaky: they only chase you when you are close.
from kite import *

def enemy_think(e):
    dx = player.x - e.x
    dy = player.y - e.y
    if e.name == "Ghost" and abs(dx) + abs(dy) > 48:
        return                      # ghosts wait in the dark
    if dx > 2:
        move(e, e.speed, 0)
    if dx < -2:
        move(e, -e.speed, 0)
    if dy > 2:
        move(e, 0, e.speed)
    if dy < -2:
        move(e, 0, -e.speed)

def on_level_start(number):
    game.background = 0
