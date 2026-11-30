# KITE C

C ist die Sprache unter fast jedem Computer: Handys, Autos, Spielkonsolen. Sie ist streng und schnell. KITE C ist ein echter Teil von C99, also lassen sich deine Spiele auch mit einem normalen C-Compiler übersetzen!

## Dein erstes C-Spiel

Jedes C-Programm bindet zuerst kite.h ein. Dann schreibst du Funktionen. Der Spielbaukasten ruft update in jedem Bild auf.

```c
#include "kite.h"

void update(void) {
  if (btnp(A))
    say("Hallo, C!");
}
```

## Typen

In C hat jede Variable einen Typ, und der Typ ändert sich nie.

- int: ganze Zahlen wie 7
- float: Zahlen wie 1.5
- bool: true oder false
- const char *: ein Text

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

Vorsicht: 7 / 2 ist in C gleich 3. Ganze Zahlen bleiben ganz! Schreib 7 / 2.0, um 3.5 zu bekommen.

## Entscheidungen und Schleifen

if, while und for funktionieren wie in Python, aber die Bedingungen stehen in ( ) und die Blöcke in { }. Jede Anweisung endet mit ;

```c
#include "kite.h"

void draw(void) {
  for (int i=0; i<5; i++)
    if (i % 2 == 0)
      circfill(20 + i*20,
               20, 6, 8);
}
```

## Funktionen

Eine Funktion sagt, was sie zurückgibt (oder void für nichts), und den Typ jedes Parameters.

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

Ein Array ist eine Reihe von Kästchen mit demselben Typ. Es kann nicht wachsen. Der KITE prüft jede Position, also liest du nie über das Ende hinaus.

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

## Structs und Zeiger

Ein struct fasst Werte zusammen. Ein Zeiger (struct ball *) erlaubt einer Funktion, das struct zu ändern, das du ihr gibst. Mit & bekommst du den Zeiger, mit -> erreichst du ein Feld.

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

player und game sind auch Zeiger: player->speed, game->score.

## switch, enum und #define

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

## Der Spielbaukasten

Der Baukasten ruft diese Funktionen auf, wenn du sie schreibst:

- void on_level_start(int number)
- void update(void) und void draw(void)
- void enemy_think(thing *e)
- void on_collect(thing *t) und void on_defeat(thing *t)

Texte kann man in C nicht mit == vergleichen (das vergleicht, wo sie gespeichert sind). Nimm same(a, b).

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

## Was KITE C weglässt

malloc, Rechnen mit Zeigern, goto, Bit-Operationen und #include von anderen Dateien. Für Spiele brauchst du sie nicht, und ohne sie kann der KITE dich beschützen.
