/* Candy Bug Hunt (C) - fix every monster! */
#include "kite.h"

int fixed = 0;

void on_defeat(thing *t) {
    fixed++;
    say(str(fixed));
}

void enemy_think(thing *e) {
    if (distance(e, player) < 80) chase(e, e->speed);
    else wander(e, e->speed * 0.4f);
}
