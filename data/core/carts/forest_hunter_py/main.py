# Forest Bug Hunt (Python) - fix every monster!
from kite import *

fixed = 0


def on_defeat(thing):
    global fixed
    fixed += 1
    say("Fixed " + str(fixed) + "!")


def enemy_think(e):
    if distance(e, player) < 80:
        chase(e, e.speed)
    else:
        wander(e, e.speed * 0.4)
