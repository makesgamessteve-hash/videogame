/* kite.h - the KITE-16 for KITE C.
   Everything your game can use: drawing, buttons, sound and the Game Kit.
   This is a real C header: the same game also compiles with a normal C compiler. */
#ifndef KITE_H
#define KITE_H
#include <stdbool.h>

#define SCREEN_W 240
#define SCREEN_H 135
#define TILE 16

enum { LEFT, RIGHT, UP, DOWN, A, B };

/* Everything in a level: you, enemies, bosses, loot and upgrades. */
typedef struct thing {
    const char *code;   /* its letter in the level, like "s" */
    const char *kind;   /* "player", "enemy", "boss", "loot" or "upgrade" */
    const char *name;
    int sprite;
    float x, y;
    int hp, max_hp;
    float speed;
    int power, value;
    int dir_x, dir_y;
    bool alive;
} thing;

/* The whole game. */
typedef struct game_state {
    int score;
    int level_number;
    int background;
    int deaths;
    bool won;
} game_state;

extern thing *player;
extern game_state *game;

/* --- drawing (colours are 0-31) --- */
void cls(int color);
void pset(int x, int y, int color);
void line(int x0, int y0, int x1, int y1, int color);
void rect(int x, int y, int w, int h, int color);
void rectfill(int x, int y, int w, int h, int color);
void circ(int x, int y, int r, int color);
void circfill(int x, int y, int r, int color);
void text(const char *s, int x, int y, int color);
void spr(int n, int x, int y);

/* --- buttons, sound, time --- */
bool btn(int b);
bool btnp(int b);
void sfx(float freq, float seconds, const char *wave);
void music(const char *name);
float time(void);
int randint(int lo, int hi);
const char *str(int n);
void print(const char *s);

/* --- maths --- */
float sqrt(float x);
float sin(float x);
float cos(float x);
int abs(int x);
int min(int a, int b);
int max(int a, int b);

/* --- the Game Kit --- */
void say(const char *message);
bool same(const char *a, const char *b);   /* do two texts match? (C's == compares addresses) */
thing *spawn(const char *code, float x, float y);
void move(thing *t, float dx, float dy);
bool near(thing *a, thing *b, float dist);
void hurt(thing *t, int amount);
float distance(thing *a, thing *b);
void chase(thing *t, float speed);
void wander(thing *t, float speed);
void start_level(int number);
bool boss_alive(void);

/* Your game can define these and the kit calls them:
   void on_level_start(int number);   void update(void);   void draw(void);
   void enemy_think(thing *e);   void on_collect(thing *t);   void on_defeat(thing *t); */

#endif
