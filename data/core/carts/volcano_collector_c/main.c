/* Volcano Coin Quest (C) - collect every coin! */
#include "kite.h"

int coins = 0;

void on_level_start(int number) {
    coins = 0;
    say("Find all the coins!");
}

void on_collect(thing *t) {
    if (same(t->kind, "loot")) {
        coins++;
        if (coins % 5 == 0) say("Five more coins!");
    }
}

void enemy_think(thing *e) {
    wander(e, e->speed / 2);
}
