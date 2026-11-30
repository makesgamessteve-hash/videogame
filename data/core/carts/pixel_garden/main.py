# Pixel Garden - your first KITE game!
# The Game Kit already does the hard work: walking (arrow keys),
# swinging your watering can (Z), coins, upgrades and the Big Weed boss.
#
# Try changing the numbers below, then press Run again.

from kite import *

def on_level_start(number):
    player.speed = 1          # try 2 for super speed!
    player.max_hp = 3         # how many hearts you have
    player.hp = player.max_hp
    game.background = 3       # a colour from the KITE palette (0-31)

def update():
    # This runs 60 times every second, after the kit moved everything.
    if game.score >= 10 and not defined("bonus_given"):
        global bonus_given
        bonus_given = True
        say("10 coins! You are rich!")
