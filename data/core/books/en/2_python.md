# KITE Python

Python is a friendly language. Real programmers use it every day. Everything you learn here also works on a real computer!

## Printing

print shows a message in the console at the bottom of the KITE.

```python
print("Hello!")
print(2 + 3)
```

## Variables

A variable is a box with a name. Put a value in, take it out later.

```python
coins = 3
coins = coins + 1
print(coins)
```

## Making decisions

if checks something. The lines that belong to it are indented by four spaces.

```python
hp = 2
if hp <= 0:
    print("Game over")
else:
    print("Still alive")
```

## Loops

for repeats something. range(5) counts 0, 1, 2, 3, 4.

```python
for i in range(5):
    print(i * i)
```

while repeats as long as something is true.

```python
n = 1
while n < 100:
    n = n * 2
print(n)
```

## Lists

A list holds many values in order. Count from 0!

```python
pets = ["cat", "dog"]
pets.append("fish")
print(pets[0], len(pets))
```

## Functions

def makes your own command. return gives a value back.

```python
def double(x):
    return x * 2

print(double(21))
```

## Drawing every frame

If your cart has a function called draw, the KITE runs it 60 times every second. update runs before it.

```python
x = 0

def update():
    global x
    x = (x + 1) % 240

def draw():
    cls(1)
    circfill(x, 60, 6, 10)
```

## Buttons

btn(LEFT), btn(RIGHT), btn(UP) and btn(DOWN) are the arrow keys. btn(A) is Z or space. btnp is only true in the first frame of a press.

```python
y = 60

def update():
    global y
    if btn(UP):
        y -= 1
    if btn(DOWN):
        y += 1

def draw():
    cls(0)
    spr(0, 100, y)
```

## What KITE Python leaves out

class, lambda, try and a few other big features are not in KITE Python yet. You won't need them for your first games.
