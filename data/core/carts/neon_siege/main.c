/* Neon Siege - a first-person shooter for the KITE-32, written in KITE C.
   The Syndicate has taken the Spire. Fight through the docks and the server halls,
   find the key cards, and stop the Warden at the top.

   Arrows: walk and turn.  C + left/right: step sideways.  A: shoot.  B: open doors.
   D: next weapon.  START: pause.

   The 3D view is the KITE-32's raycaster chip: the map below is letters, r3_tile says
   what each letter looks like, and r3_sprite puts enemies and pickups into the world. */
#include "kite.h"

#define MAP 24
#define MAX_MOBS 40
#define MAX_ITEMS 40
#define MAX_SHOTS 40
#define MAX_FX 80
#define MAX_DOORS 24
#define VIEW_H 156
#define PI 3.14159265

/* # B M N S P C walls and crates, D doors, R red and U blue doors, X the exit,
   . and : floor; on the floor: @ you, g grunt, d drone, W the Warden, e barrel,
   h medkit, a bullets, s shells, c plasma cells, r b key cards, G shotgun, L plasma rifle */
const char *maps[3][24] = {
    {
        "########################",
        "#@....:...#BBBBBB#....h#",
        "#.........B.....eB.....#",
        "#...a.....D..g...D..g..#",
        "#.........B......B.....#",
        "####D#####BBBDBBBB##D###",
        "#...#.........#........#",
        "#.g.#...e.....#..CC..s.#",
        "#...D.........D..CC....#",
        "#...#....g....#.....g..#",
        "####S##########PPPPDPPP#",
        "#..:..#..........#.....#",
        "#.G...D....g.....D..r..#",
        "#.....#..........#.....#",
        "#..h..##########S#..a..#",
        "####R##.........#####R##",
        "#.....#..g...g..#......#",
        "#..g..D.........D..s...#",
        "#.....#.e.......#......#",
        "#.....###N###N###..g...#",
        "#..s....:.....:........#",
        "#..........g...........#",
        "#.......h.........a...X#",
        "########################",
    },
    {
        "########################",
        "#@.:..#SSSSSSSSS#..c...#",
        "#.....S.........S......#",
        "#..a..D...d.....D...d..#",
        "#.....S....d....S......#",
        "#.....##########S###D###",
        "###D###.....#..........#",
        "#.....#..e..#..g...g...#",
        "#..g..D.....D..........#",
        "#.....#.....#....CC....#",
        "#.....###D###....CC..h.#",
        "##U####.....#..........#",
        "#.....#..b..########D###",
        "#..d..#.....#..........#",
        "#.....###D###..d...d...#",
        "#..h..#.....D..........#",
        "#.....#..g..#...L....s.#",
        "###D###.....#..........#",
        "#.....###U######NN##U###",
        "#..g.....:...d......:..#",
        "#.....................c#",
        "#..s......g.......d....#",
        "#.....h.......a.......X#",
        "########################",
    },
    {
        "########################",
        "#@..#MMMMMMMMMMMMMM#..h#",
        "#...M..............M...#",
        "#...D...g......g...D.c.#",
        "#...M..............M...#",
        "##D#M......e.......M#D##",
        "#..:M..............M...#",
        "#...MMMMMMMDMMMMMMMM...#",
        "#..d.....#...#.....d...#",
        "#...s....#.h.#...a.....#",
        "#..g.....#...#.....g...#",
        "####D#####NDNN#####D####",
        "#......................#",
        "#...NN......:.....NN...#",
        "#...NN............NN...#",
        "#..........W...........#",
        "#...NN............NN...#",
        "#...NN..c.........NN.c.#",
        "#..........e...........#",
        "#.h..................h.#",
        "#..........:...........#",
        "#..s.......a........s..#",
        "#.....................X#",
        "########################",
    }
};

/* ---------------- the world ---------------- */
struct mob {
    float x;
    float y;
    int kind;   /* 0 grunt, 1 drone, 2 warden, 3 barrel */
    int hp;
    int awake;
    int pose;   /* frames left showing the attack pose */
    int cool;   /* frames until the next attack */
    int hurt;
    bool alive;
};

struct item {
    float x;
    float y;
    int kind;   /* 0 medkit, 1 bullets, 2 shells, 3 cells, 4 red key, 5 blue key, 6 shotgun, 7 plasma rifle */
    bool alive;
};

struct shot {
    float x;
    float y;
    float dx;
    float dy;
    int kind;   /* 0 enemy bullet, 1 enemy plasma, 2 your plasma */
    int life;
};

struct fx {
    float x;
    float y;
    float z;
    float scale;
    int sprite;
    int cells;
    int life;   /* frames left; -1 stays (bodies, wrecks) */
};

struct door {
    int x;
    int y;
    int key;    /* 0 none, 1 red, 2 blue */
    float open;
    int timer;
};

struct hero {
    float x;
    float y;
    float a;
    int hp;
    int weapon;         /* 0 pistol, 1 shotgun, 2 plasma rifle */
    int ammo[3];
    bool has[3];
    bool red;
    bool blue;
    int cool;
    int flash;
    int hurt;
    int glow;           /* pickup flash */
    float bob;
    int kills;
};

struct mob mobs[MAX_MOBS];
struct item items[MAX_ITEMS];
struct shot shots[MAX_SHOTS];
struct fx fxs[MAX_FX];
struct door doors[MAX_DOORS];
struct hero me;
struct hero saved;      /* what you had when the level started */
int nmobs = 0;
int nitems = 0;
int ndoors = 0;
int level = 0;
int state = 0;          /* 0 title, 1 level intro, 2 playing, 3 dead, 4 level done, 5 victory, 6 paused */
int timer = 0;
int level_time = 0;
int total_time = 0;
int enemies = 0;
const char *message = "";
int message_timer = 0;

/* ---------------- little helpers ---------------- */
float absf(float v) {
    return v < 0 ? -v : v;
}

float wrap(float a) {
    while (a > PI) a -= 2 * PI;
    while (a < -PI) a += 2 * PI;
    return a;
}

float dist(float x0, float y0, float x1, float y1) {
    return sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
}

void say_key(const char *key) {
    message = tr(key);
    message_timer = 150;
}

int cell(int x, int y) {
    if (x < 0 || y < 0 || x >= MAP || y >= MAP) return '#';
    return maps[level][y][x];
}

bool blocked(float x, float y) {
    return r3_solid(x - 0.22, y - 0.22) || r3_solid(x + 0.22, y - 0.22) || r3_solid(x - 0.22, y + 0.22) ||
           r3_solid(x + 0.22, y + 0.22);
}

/* can someone at (x0, y0) see (x1, y1)? */
bool sees(float x0, float y0, float x1, float y1) {
    float d = dist(x0, y0, x1, y1);
    return r3_ray(x0, y0, atan2(y1 - y0, x1 - x0), d) >= d - 0.05;
}

void add_fx(float x, float y, float z, int sprite, int cells, float scale, int life) {
    for (int i = 0; i < MAX_FX; i++) {
        if (fxs[i].life == 0) {
            fxs[i].x = x;
            fxs[i].y = y;
            fxs[i].z = z;
            fxs[i].sprite = sprite;
            fxs[i].cells = cells;
            fxs[i].scale = scale;
            fxs[i].life = life;
            return;
        }
    }
}

void add_shot(float x, float y, float a, float speed, int kind) {
    for (int i = 0; i < MAX_SHOTS; i++) {
        if (shots[i].life <= 0) {
            shots[i].x = x;
            shots[i].y = y;
            shots[i].dx = cos(a) * speed;
            shots[i].dy = sin(a) * speed;
            shots[i].kind = kind;
            shots[i].life = 240;
            return;
        }
    }
}

/* ---------------- levels ---------------- */
void setup_tiles(void) {
    r3_tile("#", 0, -1, -1, false);
    r3_tile("B", 1, -1, -1, false);
    r3_tile("M", 2, -1, -1, false);
    r3_tile("C", 7, -1, -1, false);
    r3_tile("N", 12, -1, -1, false);
    r3_tile("S", 13, -1, -1, false);
    r3_tile("P", 14, -1, -1, false);
    r3_tile("X", 6, -1, -1, false);
    r3_tile("D", 3, 8, 10, true);
    r3_tile("R", 4, 8, 10, true);
    r3_tile("U", 5, 8, 10, true);
    r3_tile(":", -1, 9, 11, false);
    /* everything that stands on the floor gets floor and ceiling */
    const char *floors[] = {".", "@", "g", "d", "W", "h", "a", "s", "c", "r", "b", "G", "L", "e"};
    for (int i = 0; i < 14; i++) r3_tile(floors[i], -1, 8, 10, false);
}

void add_mob(float x, float y, int kind) {
    if (nmobs == MAX_MOBS) return;
    struct mob *m = &mobs[nmobs];
    m->x = x;
    m->y = y;
    m->kind = kind;
    m->hp = kind == 0 ? 30 : kind == 1 ? 40 : kind == 2 ? 500 : 10;
    m->awake = 0;
    m->pose = 0;
    m->cool = 60 + randint(0, 60);
    m->hurt = 0;
    m->alive = true;
    nmobs++;
    if (kind < 3) enemies++;
}

void add_item(float x, float y, int kind) {
    if (nitems == MAX_ITEMS) return;
    items[nitems].x = x;
    items[nitems].y = y;
    items[nitems].kind = kind;
    items[nitems].alive = true;
    nitems++;
}

void load_level(int n) {
    level = n;
    nmobs = 0;
    nitems = 0;
    ndoors = 0;
    enemies = 0;
    level_time = 0;
    for (int i = 0; i < MAX_SHOTS; i++) shots[i].life = 0;
    for (int i = 0; i < MAX_FX; i++) fxs[i].life = 0;
    setup_tiles();
    r3_map(maps[n]);
    if (n == 0) { r3_sky(1, 34); r3_fog(17, 22); }
    if (n == 1) { r3_sky(17, 34); r3_fog(0, 18); }
    if (n == 2) { r3_sky(2, 33); r3_fog(18, 24); }
    for (int y = 0; y < MAP; y++) {
        for (int x = 0; x < MAP; x++) {
            int c = cell(x, y);
            float cx = x + 0.5;
            float cy = y + 0.5;
            if (c == '@') { me.x = cx; me.y = cy; me.a = 0; }
            if (c == 'g') add_mob(cx, cy, 0);
            if (c == 'd') add_mob(cx, cy, 1);
            if (c == 'W') add_mob(cx, cy, 2);
            if (c == 'e') add_mob(cx, cy, 3);
            if (c == 'h') add_item(cx, cy, 0);
            if (c == 'a') add_item(cx, cy, 1);
            if (c == 's') add_item(cx, cy, 2);
            if (c == 'c') add_item(cx, cy, 3);
            if (c == 'r') add_item(cx, cy, 4);
            if (c == 'b') add_item(cx, cy, 5);
            if (c == 'G') add_item(cx, cy, 6);
            if (c == 'L') add_item(cx, cy, 7);
            if ((c == 'D' || c == 'R' || c == 'U') && ndoors < MAX_DOORS) {
                doors[ndoors].x = x;
                doors[ndoors].y = y;
                doors[ndoors].key = c == 'R' ? 1 : c == 'U' ? 2 : 0;
                doors[ndoors].open = 0;
                doors[ndoors].timer = 0;
                r3_door(x, y, 0);
                ndoors++;
            }
        }
    }
    me.red = false;
    me.blue = false;
    me.hurt = 0;
    me.flash = 0;
    me.cool = 0;
}

/* keep what you carry when a level starts, so dying restarts the level fairly */
void remember(void) {
    saved.hp = me.hp;
    saved.weapon = me.weapon;
    for (int i = 0; i < 3; i++) {
        saved.ammo[i] = me.ammo[i];
        saved.has[i] = me.has[i];
    }
    saved.kills = me.kills;
}

void restore(void) {
    me.hp = saved.hp < 50 ? 50 : saved.hp;
    me.weapon = saved.weapon;
    for (int i = 0; i < 3; i++) {
        me.ammo[i] = saved.ammo[i];
        me.has[i] = saved.has[i];
    }
    me.kills = saved.kills;
}

void new_game(void) {
    me.hp = 100;
    me.weapon = 0;
    me.ammo[0] = 40;
    me.ammo[1] = 0;
    me.ammo[2] = 0;
    me.has[0] = true;
    me.has[1] = false;
    me.has[2] = false;
    me.kills = 0;
    total_time = 0;
    load_level(0);
    remember();
    state = 1;
    timer = 0;
}

/* ---------------- doors ---------------- */
int door_at(int x, int y) {
    for (int i = 0; i < ndoors; i++) {
        if (doors[i].x == x && doors[i].y == y) return i;
    }
    return -1;
}

/* try to open whatever is at cell (x, y); returns true when it was a door or the exit */
bool touch(int x, int y) {
    int i = door_at(x, y);
    if (i >= 0) {
        struct door *d = &doors[i];
        if (d->key == 1 && !me.red) { if (message_timer < 60) say_key("need_red"); return true; }
        if (d->key == 2 && !me.blue) { if (message_timer < 60) say_key("need_blue"); return true; }
        if (d->timer == 0 && d->open < 0.1) sfx(90, 0.3, "square");
        d->timer = 240;
        return true;
    }
    if (cell(x, y) == 'X') {
        for (int k = 0; k < nmobs; k++) {
            if (mobs[k].kind == 2 && mobs[k].alive) { say_key("warden_alive"); return true; }
        }
        sfx(660, 0.2, "triangle");
        state = 4;
        timer = 0;
        total_time += level_time;
        return true;
    }
    return false;
}

void update_doors(void) {
    for (int i = 0; i < ndoors; i++) {
        struct door *d = &doors[i];
        if (d->timer > 0) {
            d->timer--;
            /* doors wait while someone stands in them */
            if (d->timer == 0 && (int)me.x == d->x && (int)me.y == d->y) d->timer = 30;
            d->open = d->open + 0.04 > 1 ? 1 : d->open + 0.04;
        } else if (d->open > 0) {
            d->open = d->open - 0.04 < 0 ? 0 : d->open - 0.04;
        }
        r3_door(d->x, d->y, d->open);
    }
}

/* ---------------- fighting ---------------- */
void explode(float x, float y);

void hit_player(int amount) {
    if (state != 2) return;
    me.hp -= amount;
    me.hurt = 12;
    sfx(150, 0.15, "square");
    if (me.hp <= 0) {
        me.hp = 0;
        state = 3;
        timer = 0;
        sfx(80, 0.8, "saw");
    }
}

void damage(struct mob *m, int amount, bool big) {
    if (!m->alive) return;
    m->hp -= amount;
    m->hurt = 6;
    m->awake = 1;
    if (m->kind == 0 && GORE) add_fx(m->x, m->y, 0.3 + randint(0, 30) / 100.0, 32, 1, 0.35, 14);
    else add_fx(m->x, m->y, 0.35, 34, 1, 0.3, 8);
    if (m->hp > 0) return;
    m->alive = false;
    if (m->kind == 3) { explode(m->x, m->y); return; }
    me.kills++;
    if (m->kind == 0) {
        sfx(120, 0.3, "noise");
        if (GORE && big) add_fx(m->x, m->y, 0.1, 33, 1, 0.6, -1);
        add_fx(m->x, m->y, 0, GORE ? 19 : 23, 1, 0.9, -1);
    }
    if (m->kind == 1) {
        sfx(400, 0.3, "noise");
        add_fx(m->x, m->y, 0.2, 36, 1, 0.8, 16);
        add_fx(m->x, m->y, 0, 22, 1, 0.8, -1);
    }
    if (m->kind == 2) {
        explode(m->x, m->y);
        add_fx(m->x, m->y, 0, 60, 2, 1.6, -1);
        say_key("warden_down");
    }
}

void explode(float x, float y) {
    sfx(60, 0.6, "noise");
    add_fx(x, y, 0.1, 37, 1, 1.4, 24);
    add_fx(x + 0.3, y, 0.4, 36, 1, 0.9, 18);
    for (int i = 0; i < nmobs; i++) {
        struct mob *m = &mobs[i];
        float d = dist(x, y, m->x, m->y);
        if (m->alive && d < 2.2 && d > 0.01) damage(m, (int)(80 - d * 30), true);
    }
    float pd = dist(x, y, me.x, me.y);
    if (pd < 2.2) hit_player((int)(40 - pd * 15));
}

/* your hitscan shot along angle a: the nearest enemy in the line of fire, unless a wall is closer */
void hitscan(float a, int amount, bool big) {
    float wall = r3_ray(me.x, me.y, a, 32);
    int best = -1;
    float best_d = wall;
    for (int i = 0; i < nmobs; i++) {
        struct mob *m = &mobs[i];
        if (!m->alive) continue;
        float d = dist(me.x, me.y, m->x, m->y);
        float off = wrap(atan2(m->y - me.y, m->x - me.x) - a);
        float side = absf(sin(off) * d);
        float r = m->kind == 2 ? 0.7 : 0.35;
        if (cos(off) > 0 && side < r && d < best_d) {
            best = i;
            best_d = d;
        }
    }
    if (best >= 0) damage(&mobs[best], amount, big && best_d < 3);
    else add_fx(me.x + cos(a) * (wall - 0.05), me.y + sin(a) * (wall - 0.05), 0.45, 34, 1, 0.25, 6);
}

void fire(void) {
    if (me.cool > 0) return;
    int w = me.weapon;
    bool reserve = w == 0 && me.ammo[0] + me.ammo[1] + me.ammo[2] <= 0; /* never stuck: slow emergency rounds */
    if (me.ammo[w] <= 0 && !reserve) {
        say_key("no_ammo");
        me.cool = 20;
        return;
    }
    if (!reserve) me.ammo[w]--;
    me.flash = 5;
    if (w == 0) {
        sfx(240, 0.08, "noise");
        hitscan(me.a + (randint(-10, 10) / 1000.0), 12, false);
        me.cool = reserve ? 45 : 16;
    } else if (w == 1) {
        sfx(110, 0.2, "noise");
        for (int i = 0; i < 7; i++) hitscan(me.a + (randint(-120, 120) / 1000.0), 9, true);
        me.cool = 40;
    } else {
        sfx(880, 0.1, "saw");
        add_shot(me.x + cos(me.a) * 0.4, me.y + sin(me.a) * 0.4, me.a, 0.3, 2);
        me.cool = 7;
    }
}

void think(struct mob *m) {
    if (m->kind == 3) return;
    float d = dist(m->x, m->y, me.x, me.y);
    bool see = d < 16 && sees(m->x, m->y, me.x, me.y);
    if (!m->awake) {
        if (see && d < 12) {
            m->awake = 1;
            sfx(m->kind == 1 ? 700 : 200, 0.1, "square");
        }
        return;
    }
    if (m->pose > 0) m->pose--;
    if (m->hurt > 0) m->hurt--;
    float a = atan2(me.y - m->y, me.x - m->x);
    float speed = m->kind == 0 ? 0.025 : m->kind == 1 ? 0.032 : 0.018;
    float keep = m->kind == 0 ? 2.5 : m->kind == 1 ? 4 : 3;
    if (m->kind == 2 && m->hp < 250) speed = 0.03;
    if (d > keep || !see) {
        float nx = m->x + cos(a) * speed;
        float ny = m->y + sin(a) * speed;
        if (!blocked(nx, m->y)) m->x = nx;
        if (!blocked(m->x, ny)) m->y = ny;
    }
    if (m->cool > 0) m->cool--;
    if (!see || m->cool > 0) return;
    m->pose = 10;
    if (m->kind == 0) {
        sfx(300, 0.06, "noise");
        if (randint(0, 100) < 75 - (int)(d * 5)) hit_player(randint(5, 10));
        m->cool = 50 + randint(0, 50);
    } else if (m->kind == 1) {
        sfx(500, 0.1, "saw");
        add_shot(m->x, m->y, a, 0.09, 1);
        m->cool = 70 + randint(0, 40);
    } else {
        sfx(180, 0.3, "saw");
        for (int i = -2; i <= 2; i++) add_shot(m->x, m->y, a + i * 0.18, 0.1, 1);
        m->cool = m->hp < 250 ? 50 : 80;
    }
}

void update_shots(void) {
    for (int i = 0; i < MAX_SHOTS; i++) {
        struct shot *s = &shots[i];
        if (s->life <= 0) continue;
        s->life--;
        s->x += s->dx;
        s->y += s->dy;
        if (r3_solid(s->x, s->y)) {
            s->life = 0;
            add_fx(s->x - s->dx, s->y - s->dy, 0.4, 34, 1, 0.3, 6);
            continue;
        }
        if (s->kind == 2) {
            for (int k = 0; k < nmobs; k++) {
                struct mob *m = &mobs[k];
                float r = m->kind == 2 ? 0.8 : 0.45;
                if (m->alive && dist(s->x, s->y, m->x, m->y) < r) {
                    damage(m, 25, false);
                    s->life = 0;
                    break;
                }
            }
        } else if (dist(s->x, s->y, me.x, me.y) < 0.4) {
            hit_player(s->kind == 0 ? 6 : 10);
            s->life = 0;
        }
    }
}

void pick_up(struct item *it) {
    int k = it->kind;
    if (k == 0) {
        if (me.hp >= 100) return;
        me.hp = me.hp + 25 > 100 ? 100 : me.hp + 25;
        say_key("got_medkit");
    }
    if (k == 1) { me.ammo[0] += 20; say_key("got_bullets"); }
    if (k == 2) { me.ammo[1] += 8; say_key("got_shells"); }
    if (k == 3) { me.ammo[2] += 30; say_key("got_cells"); }
    if (k == 4) { me.red = true; say_key("got_red"); }
    if (k == 5) { me.blue = true; say_key("got_blue"); }
    if (k == 6) { me.has[1] = true; me.ammo[1] += 8; me.weapon = 1; say_key("got_shotgun"); }
    if (k == 7) { me.has[2] = true; me.ammo[2] += 40; me.weapon = 2; say_key("got_plasma"); }
    it->alive = false;
    me.glow = 8;
    sfx(1320, 0.06, "triangle");
}

/* ---------------- you ---------------- */
void walk(float speed, float a) {
    float nx = me.x + cos(a) * speed;
    float ny = me.y + sin(a) * speed;
    if (!blocked(nx, me.y)) me.x = nx;
    else touch((int)(nx + (nx > me.x ? 0.22 : -0.22)), (int)me.y);
    if (!blocked(me.x, ny)) me.y = ny;
    else touch((int)me.x, (int)(ny + (ny > me.y ? 0.22 : -0.22)));
    me.bob += absf(speed) * 2.5;
}

void update_player(void) {
    if (me.cool > 0) me.cool--;
    if (me.flash > 0) me.flash--;
    if (me.hurt > 0) me.hurt--;
    if (me.glow > 0) me.glow--;
    bool strafe = btn(C);
    if (btn(LEFT)) {
        if (strafe) walk(0.05, me.a - PI / 2);
        else me.a -= 0.055;
    }
    if (btn(RIGHT)) {
        if (strafe) walk(0.05, me.a + PI / 2);
        else me.a += 0.055;
    }
    if (btn(UP)) walk(0.075, me.a);
    if (btn(DOWN)) walk(-0.05, me.a);
    if (btn(A)) fire();
    if (btnp(B)) touch((int)(me.x + cos(me.a) * 0.9), (int)(me.y + sin(me.a) * 0.9));
    if (btnp(D)) {
        for (int i = 1; i <= 3; i++) {
            int w = (me.weapon + i) % 3;
            if (me.has[w]) { me.weapon = w; break; }
        }
        sfx(500, 0.04, "square");
    }
    for (int i = 0; i < nitems; i++) {
        if (items[i].alive && dist(items[i].x, items[i].y, me.x, me.y) < 0.6) pick_up(&items[i]);
    }
}

/* ---------------- the loop ---------------- */
void update(void) {
    timer++;
    if (message_timer > 0) message_timer--;
    if (state == 0 || state == 5) {
        if (btnp(A) || btnp(START)) new_game();
        return;
    }
    if (state == 1) {
        if (timer > 20 && (btnp(A) || btnp(START))) { state = 2; timer = 0; }
        return;
    }
    if (state == 3) {
        if (timer > 60 && (btnp(A) || btnp(START))) {
            restore();
            load_level(level);
            state = 1;
            timer = 0;
        }
        return;
    }
    if (state == 4) {
        if (timer > 30 && (btnp(A) || btnp(START))) {
            if (level == 2) {
                state = 5;
                timer = 0;
                int best = load("best_time", 0);
                if (best == 0 || total_time < best) save("best_time", total_time);
            } else {
                load_level(level + 1);
                remember();
                state = 1;
                timer = 0;
            }
        }
        return;
    }
    if (btnp(START)) { state = state == 6 ? 2 : 6; return; }
    if (state == 6) return;
    level_time++;
    update_player();
    update_doors();
    for (int i = 0; i < nmobs; i++) {
        if (mobs[i].alive) think(&mobs[i]);
    }
    update_shots();
    for (int i = 0; i < MAX_FX; i++) {
        if (fxs[i].life > 0) fxs[i].life--;
    }
}

/* ---------------- drawing ---------------- */
void draw_world(float x, float y, float a, float eye) {
    view3d(0, 0, SCREEN_W, VIEW_H);
    r3_cam(x, y, a, eye, 0);
    for (int i = 0; i < nitems; i++) {
        struct item *it = &items[i];
        if (it->alive) r3_sprite(it->x, it->y, 24 + it->kind, 0.5, 0.05 + sin(timer * 0.08 + i) * 0.03, 1);
    }
    for (int i = 0; i < MAX_FX; i++) {
        struct fx *f = &fxs[i];
        if (f->life != 0) r3_sprite(f->x, f->y, f->sprite, f->scale, f->z, f->cells);
    }
    for (int i = 0; i < nmobs; i++) {
        struct mob *m = &mobs[i];
        if (!m->alive) continue;
        if (m->kind == 0) {
            int s = m->pose > 0 ? 18 : (m->awake && (timer / 12) % 2 == 1) ? 17 : 16;
            r3_sprite(m->x, m->y, s, 0.85, 0, 1);
        }
        if (m->kind == 1) r3_sprite(m->x, m->y, m->pose > 0 ? 21 : 20, 0.6, 0.35 + sin(timer * 0.1 + i) * 0.05, 1);
        if (m->kind == 2) r3_sprite(m->x, m->y, m->pose > 0 ? 58 : 56, 1.5, 0, 2);
        if (m->kind == 3) r3_sprite(m->x, m->y, 39, 0.7, 0, 1);
    }
    for (int i = 0; i < MAX_SHOTS; i++) {
        struct shot *s = &shots[i];
        if (s->life > 0) r3_sprite(s->x, s->y, s->kind == 0 ? 38 : 35, 0.3, 0.35, 1);
    }
    r3_draw();
}

void draw_weapon(void) {
    int sx = me.weapon * 32;
    int bx = (int)(sin(me.bob) * 6);
    int by = (int)(absf(cos(me.bob)) * 5);
    int kick = me.flash > 0 ? 6 : 0;
    if (me.flash > 0) sspr(96, 80, 32, 32, 140 + bx, VIEW_H - 112 + by, 40, 40);
    sspr(sx, 80, 32, 32, 112 + bx, VIEW_H - 96 + by + kick, 96, 96);
}

void draw_hud(void) {
    rectfill(0, VIEW_H, SCREEN_W, SCREEN_H - VIEW_H, 33);
    line(0, VIEW_H, SCREEN_W, VIEW_H, 37);
    spr(24, 4, VIEW_H + 4);
    text(str(me.hp), 22, VIEW_H + 9, me.hp < 30 ? 8 : 7);
    spr(25 + me.weapon, 60, VIEW_H + 4);
    text(str(me.ammo[me.weapon]), 78, VIEW_H + 9, me.ammo[me.weapon] == 0 ? 8 : 10);
    for (int i = 0; i < 3; i++) {
        int c = me.weapon == i ? 10 : me.has[i] ? 6 : 35;
        text(str(i + 1), 112 + i * 10, VIEW_H + 9, c);
    }
    if (me.red) spr(28, 150, VIEW_H + 4);
    if (me.blue) spr(29, 168, VIEW_H + 4);
    text(tr(level == 0 ? "level1" : level == 1 ? "level2" : "level3"), 192, VIEW_H + 9, 6);
    pset(SCREEN_W / 2, VIEW_H / 2, 7);
    pset(SCREEN_W / 2 - 3, VIEW_H / 2, 7);
    pset(SCREEN_W / 2 + 3, VIEW_H / 2, 7);
    if (message_timer > 0) text(message, 6, 6, 10);
    /* red edges when you are hurt, gold when you pick something up */
    if (me.hurt > 0 || me.glow > 0) {
        int c = me.hurt > 0 ? 8 : 10;
        rect(0, 0, SCREEN_W, VIEW_H, c);
        rect(1, 1, SCREEN_W - 2, VIEW_H - 2, c);
        rect(2, 2, SCREEN_W - 4, VIEW_H - 4, c);
    }
}

void box(int y, int h) {
    rectfill(10, y, SCREEN_W - 20, h, 0);
    rect(10, y, SCREEN_W - 20, h, 14);
}

void draw(void) {
    if (state == 0 || state == 5) {
        if (state == 0 && nmobs == 0) load_level(0);
        if (state == 0) draw_world(12.5, 7.5, timer * 0.004, 0.5);
        else draw_world(me.x, me.y, me.a + timer * 0.004, 0.5);
        rectfill(0, VIEW_H, SCREEN_W, SCREEN_H - VIEW_H, 0);
        box(40, 76);
        text(tr("title"), 112, 52, 14);
        text(tr("tagline"), 18, 70, 6);
        if (state == 5) {
            text(tr("victory"), 18, 86, 10);
            text(tr("time"), 18, 98, 7);
            text(str(total_time / 60), 170, 98, 7);
        } else {
            text(tr("controls"), 18, 86, 7);
            text(tr("controls2"), 18, 96, 7);
        }
        if ((timer / 30) % 2 == 0) text(tr("press"), 110, 140, 10);
        int best = load("best_time", 0);
        if (best > 0) {
            text(tr("best"), 18, 160, 13);
            text(str(best / 60), 200, 160, 13);
        }
        return;
    }
    draw_world(me.x, me.y, me.a, 0.5 + sin(me.bob * 2) * 0.012);
    draw_weapon();
    draw_hud();
    if (state == 1) {
        box(50, 50);
        text(tr(level == 0 ? "level1" : level == 1 ? "level2" : "level3"), 18, 58, 14);
        text(tr(level == 0 ? "intro1" : level == 1 ? "intro2" : "intro3"), 18, 74, 7);
        if ((timer / 30) % 2 == 0) text(tr("press"), 18, 88, 10);
    }
    if (state == 3) {
        box(60, 36);
        text(tr("dead"), 18, 68, 8);
        text(tr("press"), 18, 82, 10);
    }
    if (state == 4) {
        box(50, 56);
        text(tr("cleared"), 18, 58, 11);
        text(tr("kills"), 18, 72, 7);
        text(str(me.kills), 170, 72, 7);
        text(tr("seconds"), 18, 84, 7);
        text(str(level_time / 60), 170, 84, 7);
        text(tr("press"), 18, 96, 10);
    }
    if (state == 6) {
        box(66, 20);
        text(tr("paused"), 130, 72, 10);
    }
}
