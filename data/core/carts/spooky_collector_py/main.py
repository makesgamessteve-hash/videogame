# Spooky Coin Quest (Python) - collect every coin!
from kite import *

coins = 0


def on_level_start(number):
    global coins
    coins = 0
    say("Find all the coins!")


def on_collect(thing):
    global coins
    if thing.kind == "loot":
        coins += 1
        if coins % 5 == 0:
            say(str(coins) + " coins!")


def enemy_think(e):
    wander(e, e.speed * 0.5)
