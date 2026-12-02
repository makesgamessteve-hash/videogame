# KITE Blocks

Blocks are the easiest way to make a game. You do not type anything: you drag coloured blocks and snap them together like toy bricks. Open Pixel Garden (Blocks) or Bug Catcher on the KITE to try.

## How blocks work

- Pick a colour at the top left: Events, Player, Looks, Sound, Control, Variables, Game, Maths, Input, Lists or My blocks.
- Drag a block into the big space on the right.
- Drop it under another block and it snaps on.
- Tap a white field to change a number or a word. Tap a dark field to choose something else.
- Drag a block back to the left, or onto the X, to throw it away.

Every script starts with an orange Event block. Blocks that hang alone without an Event look darker and do nothing.

Press Python to see the real code your blocks become. Tap a block and its lines light up! This program:

- when a level starts
- set speed to 2
- say Ready!

is this Python:

```python
from kite import *

def on_level_start(number):
    player.speed = 2
    say("Ready!")
```

## Events

Events say WHEN blocks run.

- when a level starts: once at the start of every level.
- every frame: 60 times every second.
- when A is pressed: each time a button is pressed.
- how enemies move: for every enemy, every frame.
- when I collect something / when an enemy is fixed: right after it happens.
- when drawing: to paint extra things on top of the game.

```python
from kite import *

def update():
    if btnp(A):
        say("Pressed A!")
```

## Player and looks

Blue blocks change you: speed, hearts, power and where you stand. Purple blocks change what you see: say a message, change the background colour or the player picture, write text, draw circles.

```python
from kite import *

def on_level_start(number):
    player.max_hp = 5
    player.speed = 2
    game.background = 12
```

## Sound

Pink blocks play sounds. A note needs a pitch (440 is the note A) and how many seconds it lasts.

```python
from kite import *

def on_collect(thing):
    sfx(880, 0.1, "square")
```

## Control

- repeat 3 times: runs the blocks inside it three times.
- if: runs the blocks inside only when the green or yellow block in its hole is true.
- if ... else: one group when it is true, the other when it is not.

```python
from kite import *

def on_level_start(number):
    for count in range(3):
        say("Hooray!")
```

## Variables

A variable is a box with a name that remembers a number. Make one with + New variable. Then set it, change it, or plug it into another block.

```python
from kite import *

caught = 0

def on_collect(thing):
    global caught
    caught += 1
    say(str(caught))
```

## Game and maths

Green blocks know about the game: points, hearts, the level number, where you are, how far away an enemy is, and whether the boss is still there. Make enemies chase you, add points, make things appear, or jump to the next level.

Light green Maths blocks calculate: + - * /, random numbers, compare with < > =, join words together, and make text a value you can keep in a list.

```python
from kite import *

def enemy_think(thing):
    if randint(1, 6) == 1:
        chase(thing, 2)
    else:
        wander(thing, 1)
```

## Big games

Blocks can make whole KITE-32 games too. Gem Cascade is one: open it and look!

- when the game starts: once, before anything else.
- Lists keep many numbers in one variable. Items count from 0.
- My blocks: define a block once, then use do or result of anywhere. Report gives back a number.
- for i from 0 to 9, and while: loops that count or wait.
- Input knows the mouse and the C, D and START buttons.
- save and saved remember things after the game is switched off.

```python
from kite import *

board = 0
i = 0

def biggest():
    global best, i
    best = 0
    for i in range(0, 4):
        if board[i] > best:
            best = board[i]
    return best

def start():
    global board, i
    board = []
    for i in range(0, 4):
        board.append(i * 3)
    print(biggest())

start()
```

## Ready for text?

When your scripts get big, press Convert. Your cart becomes a Python cart with exactly the code you saw in the Python view. Read the KITE Python book next!
