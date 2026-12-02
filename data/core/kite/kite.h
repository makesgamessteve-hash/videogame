/* kite.h - the KITE-16 for KITE C.
   Everything your game can use: drawing, buttons, sound and the Game Kit.
   This is a real C header: the same game also compiles with a normal C compiler. */
#ifndef KITE_H
#define KITE_H
#include <stdbool.h>

#define TILE 16

/* The screen: 240 x 135 on the KITE-16, 320 x 180 on the KITE-32. */
extern const int SCREEN_W;
extern const int SCREEN_H;

enum { LEFT, RIGHT, UP, DOWN, A, B, C, D, START };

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
int text(const char *s, int x, int y, int color);   /* returns the width it drew */
void spr(int n, int x, int y, ...);                 /* more: bool flip, int w, int h (in cells) */

/* --- buttons, sound, time --- */
bool btn(int b);
bool btnp(int b);
void sfx(float freq, float seconds, const char *wave);
void music(const char *name);
float time(void);
int randint(int lo, int hi);
const char *str(int n);
void print(const char *s);

/* --- the KITE-32 (cart.json "machine": "kite32"; SCREEN_W/SCREEN_H are then 320 x 180) --- */
extern bool GORE;            /* false when the player switched blood and gore off */
extern const char *LANG;     /* "en" or "de" */
void sspr(int sx, int sy, int sw, int sh, int dx, int dy, int dw, int dh);
void pal(int color, int rgb);                 /* 0xRRGGBB */
int mouse_x(void);
int mouse_y(void);
bool mouse_btn(int b);                        /* 0 left, 1 right */
bool mouse_btnp(int b);
void save(const char *key, int value);        /* kept between plays */
int load(const char *key, int otherwise);
const char *tr(const char *key);              /* the cart's text in the player's language */
void view3d(int x, int y, int w, int h);      /* where the 3D chips draw (0 0 0 0 = everywhere) */
/* raycaster chip: a grid of letters, seen in first person */
void r3_tile(const char *letter, int wall, int floor, int ceil, bool door);
void r3_map(const char *rows[]);
void r3_cam(float x, float y, float angle, float eye, float pitch);
void r3_sky(int ceil_color, int floor_color);
void r3_fog(int color, float distance);
void r3_door(int x, int y, float open);
void r3_sprite(float x, float y, int sprite, float scale, float z, int cells); /* cells: 1 = 16x16, 2 = 32x32 */
void r3_draw(void);
float r3_ray(float x, float y, float angle, float max_distance);
bool r3_solid(float x, float y);
/* vector chip: your own 3D models, flat shaded */
int v3_mesh(void);
int v3_vert(int mesh, float x, float y, float z);
void v3_face(int mesh, int a, int b, int c, int color);
void v3_cam(float x, float y, float z, float yaw, float pitch, float roll);
void v3_fov(float degrees);
void v3_light(float x, float y, float z);
void v3_draw(int mesh, float x, float y, float z, float yaw, float pitch, float roll, float scale);
void v3_line(float x1, float y1, float z1, float x2, float y2, float z2, int color);
void v3_point(float x, float y, float z, int color);
void v3_render(bool wireframe);
int v3_sx(float x, float y, float z);         /* screen position, or -1 when not visible */
int v3_sy(float x, float y, float z);

/* --- maths --- */
float sqrt(float x);
float sin(float x);
float cos(float x);
float atan2(float y, float x);
float floor(float x);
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
