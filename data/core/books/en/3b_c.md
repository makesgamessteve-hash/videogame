# KITE C

C is the language under almost every computer: phones, cars, game consoles. It is strict and fast. KITE C is a real part of C99, so your games also compile with a normal C compiler!

## Your first C game

Every C program starts by including kite.h. Then you write functions. The Game Kit calls update every frame.

```c
#include "kite.h"

void update(void) {
  if (btnp(A))
    say("Hello, C!");
}
```

## Types

In C every variable has a type, and the type never changes.

- int: whole numbers like 7
- float: numbers like 1.5
- bool: true or false
- const char *: a text

```c
#include "kite.h"

int lives = 3;
float speed = 1.5f;
bool brave = true;
const char *hi = "Hi!";

void update(void) {
  if (brave && lives > 0)
    say(hi);
}
```

Careful: 7 / 2 is 3 in C. Whole numbers stay whole! Write 7 / 2.0 to get 3.5.

## Decisions and loops

if, while and for work like in Python, but the conditions go in ( ) and the blocks go in { }. Every statement ends with ;

```c
#include "kite.h"

void draw(void) {
  for (int i=0; i<5; i++)
    if (i % 2 == 0)
      circfill(20 + i*20,
               20, 6, 8);
}
```

## Functions

A function says what it gives back (or void for nothing) and the type of each parameter.

```c
#include "kite.h"

int twice(int n) {
  return n * 2;
}

void on_level_start(
    int n) {
  player->hp = twice(2);
}
```

## Arrays

An array is a row of boxes of the same type. It can't grow. The KITE checks every position, so you never read past the end.

```c
#include "kite.h"

int scores[5] = {3, 1, 4};

int best(void) {
  int b = 0;
  for (int i=0; i<5; i++)
    b = max(b, scores[i]);
  return b;
}
```

## Structs and pointers

A struct groups values. A pointer (struct ball *) lets a function change the struct you give it. Use & to get the pointer and -> to reach a field.

```c
#include "kite.h"

struct ball {
  float x, y;
};

struct ball b = {10, 20};

void push(struct ball *p) {
  p->x += 1;
}

void update(void) {
  push(&b);
}
```

player and game are pointers too: player->speed, game->score.

## switch, enum and #define

```c
#include "kite.h"

#define BONUS 5
enum { CALM, ANGRY };
int mood = CALM;

void update(void) {
  switch (mood) {
  case CALM:
    game->score = BONUS;
    break;
  default:
    say("Grr!");
  }
}
```

## The Game Kit

The kit calls these if you write them:

- void on_level_start(int number)
- void update(void) and void draw(void)
- void enemy_think(thing *e)
- void on_collect(thing *t) and void on_defeat(thing *t)

Texts can't be compared with == in C (that compares where they are stored). Use same(a, b).

```c
#include "kite.h"

void enemy_think(
    thing *e) {
  if (same(e->name,
           "Ghost"))
    wander(e, 0.5f);
  else
    chase(e, e->speed);
}
```

## What KITE C leaves out

malloc, pointer maths, goto, bit operations and #include of other files. You don't need them for games, and without them the KITE can keep you safe.
