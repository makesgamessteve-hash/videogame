/* Candy Time Trial (C) - how fast can you reach the exit? */
#include "kite.h"

int ticks = 0;

void on_level_start(int number) { ticks = 0; }

void update(void) { ticks++; }

void draw(void) {
    text(str(ticks / 60), 200, 2, 7);
}
