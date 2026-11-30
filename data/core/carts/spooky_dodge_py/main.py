# Spooky Dash & Dodge (Python) - you are fast, they are faster!
from kite import *


def on_level_start(number):
    player.speed = 1.6
    player.max_hp = 5
    player.hp = 5
    say("Dodge them all!")


def enemy_think(e):
    chase(e, e.speed * 1.3)
