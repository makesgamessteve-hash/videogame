/* Crystal Caves - a KITE C game.
   The cave remembers every gem you find, and blobs and ghosts
   take turns: some patrol, some chase. */
#include "kite.h"

#define MAX_GEMS 50

struct gem_log {
    int found;
    int points[MAX_GEMS];
};

struct gem_log log;
int patrol_timer = 0;

void on_level_start(int number) {
    game->background = 0;
    player->speed = 1.2;
    switch (number) {
    case 0:
        say("Find the crystals!");
        break;
    case 1:
        say("The Rock Golem guards the geode...");
        break;
    default:
        say("Deeper and deeper!");
    }
}

void enemy_think(thing *e) {
    float d = distance(e, player);
    if (same(e->name, "Ghost") && d > 48) {
        return; /* ghosts wait in the dark */
    }
    if (d < 80) {
        chase(e, e->speed);
    } else {
        wander(e, e->speed / 2);
    }
}

void on_collect(thing *t) {
    if (same(t->name, "Gem") && log.found < MAX_GEMS) {
        log.points[log.found] = game->score;
        log.found++;
        sfx(1320, 0.08f, "triangle");
    }
}

void draw(void) {
    /* a little crystal counter in the corner */
    for (int i = 0; i < log.found && i < 10; i++) {
        rectfill(4 + i * 6, SCREEN_H - 8, 4, 4, 12);
    }
}
