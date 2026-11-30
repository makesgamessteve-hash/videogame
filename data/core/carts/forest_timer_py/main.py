# Forest Time Trial (Python) - how fast can you reach the exit?
from kite import *

ticks = 0


def on_level_start(number):
    global ticks
    ticks = 0


def update():
    global ticks
    ticks += 1


def draw():
    text("Time " + str(ticks // 60), 160, 2, 7)
