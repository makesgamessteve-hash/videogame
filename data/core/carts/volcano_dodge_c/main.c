/* Volcano Dash & Dodge (C) - you are fast, they are faster! */
#include "kite.h"

void on_level_start(int number) {
    player->speed = 1.6f;
    player->max_hp = 5;
    player->hp = 5;
    say("Dodge them all!");
}

void enemy_think(thing *e) {
    chase(e, e->speed * 1.3f);
}
