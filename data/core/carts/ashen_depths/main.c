/* Ashen Depths - an action role-playing game for the KITE-32, written in KITE C.
   Go down through three floors of a burning crypt to the Ash King. Every floor is built
   new from rooms and corridors. Monsters drop gold, potions and gear with random powers.

   Arrows: walk.  A: swing your weapon.  B: fireball (costs mana).  C: red potion.
   D: your bag (Up/Down to pick, A to wear it, B to drop it).  START: pause. */
#include "kite.h"

#define MW 48
#define MH 32
#define MAX_MOBS 48
#define MAX_LOOT 40
#define MAX_SHOTS 40
#define MAX_FX 40
#define MAX_ROOMS 14
#define BAG 8
#define VIEW_H 160
#define T 16

/* map cells */
#define WALL 0
#define FLOOR 1
#define STAIRS 2
#define TORCH 3
#define BONES 4
#define LAVA 5

int grid[MH][MW];

struct room {
    int x;
    int y;
    int w;
    int h;
};

struct mob {
    float x;
    float y;
    int kind;       /* 0 skeleton, 1 cultist, 2 bat, 3 brute, 4 the Ash King */
    int hp;
    int max_hp;
    int cool;
    int hurt;
    int anim;
    float vx;
    float vy;
    bool alive;
};

/* kind: 0 sword, 1 axe, 2 armor, 3 ring, 4 helm; rarity 0 plain, 1 magic, 2 rare */
struct item {
    int kind;
    int rarity;
    int power;
    int bonus;      /* rings: 0 more life, 1 more mana, 2 more criticals */
    int prefix;
    int suffix;
};

struct drop {
    float x;
    float y;
    int what;       /* -1 gold, -2 red potion, -3 blue potion, 0 an item */
    int amount;
    bool alive;
    struct item it;
};

struct shot {
    float x;
    float y;
    float vx;
    float vy;
    int life;
    bool mine;
};

struct fx {
    float x;
    float y;
    int sprite;
    int size;
    int life;       /* -1 stays */
};

struct hero {
    float x;
    float y;
    int face;       /* 0 down, 1 up, 2 right, 3 left */
    int hp;
    int max_hp;
    int mana;
    int max_mana;
    int level;
    int xp;
    int next;
    int gold;
    int red;
    int blue;
    int cool;
    int hurt;
    int swing;
    int anim;
    int kills;
};

struct room rooms[MAX_ROOMS];
struct mob mobs[MAX_MOBS];
struct drop drops[MAX_LOOT];
struct shot shots[MAX_SHOTS];
struct fx fxs[MAX_FX];
struct item worn[3];        /* weapon, armor, ring */
struct item bag[BAG];
struct hero me;
int nrooms = 0;
int nmobs = 0;
int bag_n = 0;
int floor_no = 1;
int state = 0;              /* 0 title, 1 play, 2 bag, 3 camp, 4 dead, 5 won, 6 paused, 7 floor intro */
int timer = 0;
int pick = 0;
float cam_x = 0;
float cam_y = 0;
const char *message = "";
int message_timer = 0;

const char *PREFIX[] = {"", "Sharp ", "Cruel ", "Ember ", "Grim "};
const char *SUFFIX[] = {"", " of Ash", " of Might", " of the Bat", " of Embers"};
const char *BASE[] = {"Sword", "Axe", "Armor", "Ring", "Helm"};

/* ---------------- helpers ---------------- */
float absf(float v) {
    return v < 0 ? -v : v;
}

float dist(float x0, float y0, float x1, float y1) {
    return sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
}

void say_key(const char *key) {
    message = tr(key);
    message_timer = 120;
}

int cell(int x, int y) {
    if (x < 0 || y < 0 || x >= MW || y >= MH) return WALL;
    return grid[y][x];
}

bool walkable(float px, float py) {
    int c = cell((int)(px / T), (int)(py / T));
    return c == FLOOR || c == STAIRS || c == BONES;
}

bool free_at(float px, float py) {
    return walkable(px - 5, py - 3) && walkable(px + 5, py - 3) && walkable(px - 5, py + 6) && walkable(px + 5, py + 6);
}

/* nothing but floor between two points? (sampled every half tile) */
bool clear_line(float x0, float y0, float x1, float y1) {
    float d = dist(x0, y0, x1, y1);
    int steps = (int)(d / 8);
    for (int i = 1; i < steps; i++) {
        float t = i * 1.0 / steps;
        if (!walkable(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)) return false;
    }
    return true;
}

void add_fx(float x, float y, int sprite, int size, int life) {
    for (int i = 0; i < MAX_FX; i++) {
        if (fxs[i].life == 0) {
            fxs[i].x = x;
            fxs[i].y = y;
            fxs[i].sprite = sprite;
            fxs[i].size = size;
            fxs[i].life = life;
            return;
        }
    }
}

void add_shot(float x, float y, float dx, float dy, bool mine) {
    for (int i = 0; i < MAX_SHOTS; i++) {
        if (shots[i].life <= 0) {
            float d = sqrt(dx * dx + dy * dy);
            if (d < 0.01) d = 1;
            shots[i].x = x;
            shots[i].y = y;
            shots[i].vx = dx / d * (mine ? 4 : 2.2);
            shots[i].vy = dy / d * (mine ? 4 : 2.2);
            shots[i].life = 90;
            shots[i].mine = mine;
            return;
        }
    }
}

void copy_item(struct item *to, struct item *from) {
    to->kind = from->kind;
    to->rarity = from->rarity;
    to->power = from->power;
    to->bonus = from->bonus;
    to->prefix = from->prefix;
    to->suffix = from->suffix;
}

/* ---------------- your gear ---------------- */
int slot_of(int kind) {
    if (kind <= 1) return 0;
    if (kind == 3) return 2;
    return 1;
}

int armor_value(void) {
    return worn[1].kind >= 0 ? worn[1].power : 0;
}

int ring_bonus(int which) {
    if (worn[2].kind < 0 || worn[2].bonus != which) return 0;
    return worn[2].power;
}

void update_stats(void) {
    me.max_hp = 60 + me.level * 12 + ring_bonus(0) * 5;
    me.max_mana = 30 + me.level * 5 + ring_bonus(1) * 4;
    if (me.hp > me.max_hp) me.hp = me.max_hp;
    if (me.mana > me.max_mana) me.mana = me.max_mana;
}

void make_item(struct item *it, int level) {
    it->kind = randint(0, 4);
    int r = randint(0, 100);
    it->rarity = r < 60 ? 0 : r < 90 ? 1 : 2;
    it->power = 2 + level * 2 + randint(0, level + 2) + it->rarity * 2;
    if (it->kind == 3) it->power = 2 + level + it->rarity * 2;
    it->bonus = randint(0, 2);
    it->prefix = it->rarity >= 1 ? randint(1, 4) : 0;
    it->suffix = it->rarity == 2 ? randint(1, 4) : 0;
}

int rarity_color(int r) {
    return r == 0 ? 7 : r == 1 ? 12 : 10;
}

int item_sprite(int kind) {
    return kind == 0 ? 24 : kind == 1 ? 25 : kind == 2 ? 26 : kind == 3 ? 27 : 31;
}

/* the name is drawn in pieces: KITE C cannot join texts, so each piece follows the last */
int draw_name(struct item *it, int x, int y) {
    int c = rarity_color(it->rarity);
    x += text(PREFIX[it->prefix], x, y, c);
    x += text(BASE[it->kind], x, y, c);
    x += text(SUFFIX[it->suffix], x, y, c);
    return x;
}

/* ---------------- building a floor ---------------- */
bool room_fits(int x, int y, int w, int h) {
    if (x < 1 || y < 1 || x + w >= MW - 1 || y + h >= MH - 1) return false;
    for (int i = 0; i < nrooms; i++) {
        struct room *r = &rooms[i];
        if (x <= r->x + r->w + 1 && x + w + 1 >= r->x && y <= r->y + r->h + 1 && y + h + 1 >= r->y) return false;
    }
    return true;
}

void carve(int x0, int y0, int x1, int y1) {
    for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
            if (x > 0 && y > 0 && x < MW - 1 && y < MH - 1 && grid[y][x] == WALL) grid[y][x] = FLOOR;
        }
    }
}

void add_mob(float x, float y, int kind) {
    if (nmobs == MAX_MOBS) return;
    struct mob *m = &mobs[nmobs];
    int hp = kind == 0 ? 24 : kind == 1 ? 18 : kind == 2 ? 10 : kind == 3 ? 60 : 500;
    m->x = x;
    m->y = y;
    m->kind = kind;
    m->max_hp = hp + (kind < 4 ? (floor_no - 1) * hp / 2 : 0);
    m->hp = m->max_hp;
    m->cool = 60;
    m->hurt = 0;
    m->anim = randint(0, 30);
    m->vx = 0;
    m->vy = 0;
    m->alive = true;
    nmobs++;
}

void build_floor(void) {
    for (int y = 0; y < MH; y++) {
        for (int x = 0; x < MW; x++) grid[y][x] = WALL;
    }
    nrooms = 0;
    nmobs = 0;
    for (int i = 0; i < MAX_LOOT; i++) drops[i].alive = false;
    for (int i = 0; i < MAX_SHOTS; i++) shots[i].life = 0;
    for (int i = 0; i < MAX_FX; i++) fxs[i].life = 0;
    if (floor_no == 4) {
        /* the Ash King's hall: one big room with lava pools */
        rooms[0].x = 6;
        rooms[0].y = 6;
        rooms[0].w = 30;
        rooms[0].h = 16;
        nrooms = 1;
        carve(6, 6, 35, 21);
        for (int i = 0; i < 6; i++) {
            int lx = 10 + i * 4;
            grid[9 + (i % 2) * 8][lx] = LAVA;
        }
        add_mob(28 * T, 13 * T, 4);
        me.x = 8 * T + 8;
        me.y = 13 * T + 8;
    } else {
        for (int tries = 0; tries < 300 && nrooms < MAX_ROOMS; tries++) {
            int w = randint(5, 10);
            int h = randint(4, 7);
            int x = randint(1, MW - w - 2);
            int y = randint(1, MH - h - 2);
            if (room_fits(x, y, w, h)) {
                rooms[nrooms].x = x;
                rooms[nrooms].y = y;
                rooms[nrooms].w = w;
                rooms[nrooms].h = h;
                carve(x, y, x + w - 1, y + h - 1);
                if (nrooms > 0) {
                    /* an L-shaped corridor to the room before */
                    struct room *a = &rooms[nrooms - 1];
                    int ax = a->x + a->w / 2;
                    int ay = a->y + a->h / 2;
                    int bx = x + w / 2;
                    int by = y + h / 2;
                    carve(ax < bx ? ax : bx, ay, ax < bx ? bx : ax, ay);
                    carve(bx, ay < by ? ay : by, bx, ay < by ? by : ay);
                }
                nrooms++;
            }
        }
        me.x = (rooms[0].x + rooms[0].w / 2) * T + 8;
        me.y = (rooms[0].y + rooms[0].h / 2) * T + 8;
        struct room *last = &rooms[nrooms - 1];
        grid[last->y + last->h / 2][last->x + last->w / 2] = STAIRS;
        for (int i = 1; i < nrooms; i++) {
            struct room *r = &rooms[i];
            int n = randint(1, 2) + floor_no;
            for (int k = 0; k < n; k++) {
                int kind = randint(0, 9);
                kind = kind < 4 ? 0 : kind < 6 ? 2 : kind < 8 ? 1 : (floor_no > 1 ? 3 : 0);
                add_mob((r->x + randint(0, r->w - 1)) * T + 8, (r->y + randint(0, r->h - 1)) * T + 8, kind);
            }
            if (randint(0, 2) == 0) grid[r->y + randint(0, r->h - 1)][r->x + randint(0, r->w - 1)] = BONES;
        }
    }
    /* torches on walls above floor */
    for (int y = 1; y < MH - 1; y++) {
        for (int x = 1; x < MW - 1; x++) {
            if (grid[y][x] == WALL && grid[y + 1][x] == FLOOR && randint(0, 7) == 0) grid[y][x] = TORCH;
        }
    }
}

/* ---------------- saving between floors ---------------- */
void save_item(int slot, struct item *it) {
    const char *keys[] = {"w_", "a_", "r_"};
    save(keys[slot], it->kind);
    if (slot == 0) { save("w_rar", it->rarity); save("w_pow", it->power); save("w_bon", it->bonus); save("w_pre", it->prefix); save("w_suf", it->suffix); }
    if (slot == 1) { save("a_rar", it->rarity); save("a_pow", it->power); save("a_bon", it->bonus); save("a_pre", it->prefix); save("a_suf", it->suffix); }
    if (slot == 2) { save("r_rar", it->rarity); save("r_pow", it->power); save("r_bon", it->bonus); save("r_pre", it->prefix); save("r_suf", it->suffix); }
}

void load_item(int slot, struct item *it) {
    const char *keys[] = {"w_", "a_", "r_"};
    it->kind = load(keys[slot], -1);
    if (slot == 0) { it->rarity = load("w_rar", 0); it->power = load("w_pow", 4); it->bonus = load("w_bon", 0); it->prefix = load("w_pre", 0); it->suffix = load("w_suf", 0); }
    if (slot == 1) { it->rarity = load("a_rar", 0); it->power = load("a_pow", 0); it->bonus = load("a_bon", 0); it->prefix = load("a_pre", 0); it->suffix = load("a_suf", 0); }
    if (slot == 2) { it->rarity = load("r_rar", 0); it->power = load("r_pow", 0); it->bonus = load("r_bon", 0); it->prefix = load("r_pre", 0); it->suffix = load("r_suf", 0); }
}

void save_hero(void) {
    save("floor", floor_no);
    save("level", me.level);
    save("xp", me.xp);
    save("gold", me.gold);
    save("red", me.red);
    save("blue", me.blue);
    for (int i = 0; i < 3; i++) save_item(i, &worn[i]);
}

void new_hero(void) {
    me.level = 1;
    me.xp = 0;
    me.gold = 0;
    me.red = 3;
    me.blue = 1;
    me.kills = 0;
    worn[0].kind = 0;
    worn[0].rarity = 0;
    worn[0].power = 6;
    worn[0].bonus = 0;
    worn[0].prefix = 0;
    worn[0].suffix = 0;
    worn[1].kind = -1;
    worn[2].kind = -1;
    bag_n = 0;
    floor_no = 1;
}

void start_floor(void) {
    me.next = me.level * 40;
    update_stats();
    me.hp = me.max_hp;
    me.mana = me.max_mana;
    me.cool = 0;
    me.hurt = 0;
    me.swing = 0;
    me.face = 0;
    build_floor();
    state = 7;
    timer = 0;
}

/* ---------------- fighting ---------------- */
void gain_xp(int n) {
    me.xp += n;
    while (me.xp >= me.next) {
        me.xp -= me.next;
        me.level++;
        me.next = me.level * 40;
        update_stats();
        me.hp = me.max_hp;
        me.mana = me.max_mana;
        say_key("level_up");
        sfx(1046, 0.4, "triangle");
    }
}

void drop_loot(float x, float y, int bonus) {
    for (int i = 0; i < MAX_LOOT; i++) {
        if (!drops[i].alive) {
            struct drop *d = &drops[i];
            int r = randint(0, 100) - bonus;
            d->x = x;
            d->y = y;
            d->alive = true;
            d->amount = 0;
            if (r < 35) {
                d->what = 0;
                make_item(&d->it, floor_no);
            } else if (r < 65) {
                d->what = -1;
                d->amount = randint(5, 15) * floor_no;
            } else if (r < 85) {
                d->what = -2;
            } else {
                d->what = -3;
            }
            return;
        }
    }
}

void hurt_mob(struct mob *m, int amount) {
    if (!m->alive) return;
    if (ring_bonus(2) > 0 && randint(0, 100) < ring_bonus(2) * 5) {
        amount *= 2;
        say_key("critical");
    }
    m->hp -= amount;
    m->hurt = 8;
    if (GORE && m->kind != 0 && m->kind != 4) add_fx(m->x, m->y, 35, 1, 20);
    sfx(200, 0.06, "noise");
    if (m->hp > 0) return;
    m->alive = false;
    me.kills++;
    gain_xp(m->kind == 3 ? 25 : m->kind == 4 ? 300 : 10 + floor_no * 2);
    if (m->kind == 0) add_fx(m->x, m->y, 36, 1, -1);
    else if (GORE) add_fx(m->x, m->y, 35, 1, -1);
    if (m->kind == 4) {
        say_key("king_down");
        state = 5;
        timer = 0;
        save("won", 1);
        sfx(130, 1.0, "saw");
        return;
    }
    if (randint(0, 100) < (m->kind == 3 ? 90 : 45)) drop_loot(m->x, m->y, m->kind == 3 ? 20 : 0);
}

void hurt_me(int amount) {
    if (me.hurt > 0) return;
    int dmg = amount * 20 / (20 + armor_value());
    if (dmg < 1) dmg = 1;
    me.hp -= dmg;
    me.hurt = 20;
    sfx(150, 0.12, "square");
    if (me.hp <= 0) {
        me.hp = 0;
        state = 4;
        timer = 0;
        sfx(80, 0.8, "saw");
    }
}

float face_x(void) {
    return me.face == 2 ? 1 : me.face == 3 ? -1 : 0;
}

float face_y(void) {
    return me.face == 0 ? 1 : me.face == 1 ? -1 : 0;
}

void swing(void) {
    me.swing = 10;
    me.cool = worn[0].kind == 1 ? 26 : 18;
    sfx(330, 0.05, "noise");
    float hx = me.x + face_x() * 14;
    float hy = me.y + face_y() * 14;
    int base = worn[0].power + me.level * 2;
    if (worn[0].kind == 1) base = base * 3 / 2;     /* axes hit harder but slower */
    for (int i = 0; i < nmobs; i++) {
        struct mob *m = &mobs[i];
        float r = m->kind == 4 ? 26 : 15;
        if (m->alive && dist(hx, hy, m->x, m->y) < r) {
            hurt_mob(m, base + randint(0, base / 3));
            m->vx = face_x() * 3;
            m->vy = face_y() * 3;
        }
    }
}

void cast(void) {
    if (me.mana < 10) {
        say_key("no_mana");
        me.cool = 20;
        return;
    }
    me.mana -= 10;
    me.cool = 22;
    add_shot(me.x, me.y, face_x(), face_y(), true);
    sfx(700, 0.15, "saw");
}

void use_potion(bool red) {
    if (red) {
        if (me.red <= 0) { say_key("no_potion"); return; }
        me.red--;
        me.hp = me.hp + 40 > me.max_hp ? me.max_hp : me.hp + 40;
    } else {
        if (me.blue <= 0) { say_key("no_potion"); return; }
        me.blue--;
        me.mana = me.max_mana;
    }
    sfx(500, 0.2, "triangle");
}

void think(struct mob *m) {
    m->anim++;
    if (m->hurt > 0) m->hurt--;
    if (m->cool > 0) m->cool--;
    float d = dist(m->x, m->y, me.x, me.y);
    /* pushed back by a hit */
    if (absf(m->vx) + absf(m->vy) > 0.1) {
        if (free_at(m->x + m->vx, m->y + m->vy)) {
            m->x += m->vx;
            m->y += m->vy;
        }
        m->vx *= 0.7;
        m->vy *= 0.7;
    }
    bool sees = d < 140 && clear_line(m->x, m->y, me.x, me.y);
    if (!sees && m->kind != 4) return;
    float dx = (me.x - m->x) / (d + 0.01);
    float dy = (me.y - m->y) / (d + 0.01);
    float speed = m->kind == 0 ? 0.6 : m->kind == 1 ? 0.5 : m->kind == 2 ? 1.3 : m->kind == 3 ? 0.45 : 0.4;
    if (m->kind == 2) {   /* bats flutter */
        dx += sin(m->anim * 0.2) * 0.8;
        dy += cos(m->anim * 0.23) * 0.8;
    }
    bool keep_away = m->kind == 1 && d < 60;
    if (keep_away) {
        dx = -dx;
        dy = -dy;
    }
    if (d > 12 || keep_away) {
        if (free_at(m->x + dx * speed, m->y)) m->x += dx * speed;
        if (free_at(m->x, m->y + dy * speed)) m->y += dy * speed;
    }
    if (m->cool > 0) return;
    if (m->kind == 1 && d < 130) {
        add_shot(m->x, m->y, me.x - m->x, me.y - m->y, false);
        m->cool = 90;
        sfx(500, 0.08, "saw");
    } else if (m->kind == 4) {
        if (m->anim % 2 == 0) {
            for (int i = 0; i < 10; i++) add_shot(m->x, m->y, cos(i * 0.628), sin(i * 0.628), false);
            add_fx(m->x - 8, m->y - 8, 38, 2, 20);
            sfx(110, 0.5, "noise");
        } else {
            add_mob(m->x - 30, m->y, 0);
            add_mob(m->x + 30, m->y, 0);
        }
        m->cool = m->hp < m->max_hp / 2 ? 150 : 220;
    } else if (d < (m->kind == 3 ? 20 : 16)) {
        hurt_me((m->kind == 3 ? 14 : m->kind == 2 ? 4 : 7) + floor_no * 2);
        m->cool = m->kind == 2 ? 40 : 60;
    }
}

void update_shots(void) {
    for (int i = 0; i < MAX_SHOTS; i++) {
        struct shot *s = &shots[i];
        if (s->life <= 0) continue;
        s->life--;
        s->x += s->vx;
        s->y += s->vy;
        if (!walkable(s->x, s->y)) {
            s->life = 0;
            continue;
        }
        if (s->mine) {
            for (int k = 0; k < nmobs; k++) {
                struct mob *m = &mobs[k];
                if (m->alive && dist(s->x, s->y, m->x, m->y) < (m->kind == 4 ? 22 : 12)) {
                    hurt_mob(m, 14 + me.level * 3);
                    s->life = 0;
                    break;
                }
            }
        } else if (dist(s->x, s->y, me.x, me.y) < 9) {
            hurt_me(8 + floor_no * 2);
            s->life = 0;
        }
    }
}

void pick_up(void) {
    for (int i = 0; i < MAX_LOOT; i++) {
        struct drop *d = &drops[i];
        if (!d->alive || dist(d->x, d->y, me.x, me.y) > 12) continue;
        if (d->what == -1) { me.gold += d->amount; say_key("got_gold"); }
        else if (d->what == -2) { me.red++; say_key("got_red"); }
        else if (d->what == -3) { me.blue++; say_key("got_blue"); }
        else {
            if (bag_n >= BAG) { if (message_timer < 30) say_key("bag_full"); continue; }
            copy_item(&bag[bag_n], &d->it);
            bag_n++;
            say_key("got_item");
        }
        d->alive = false;
        sfx(1200, 0.05, "triangle");
    }
}

/* wear the picked bag item; what you wore goes into the bag */
void wear(int i) {
    struct item old;
    int s = slot_of(bag[i].kind);
    copy_item(&old, &worn[s]);
    copy_item(&worn[s], &bag[i]);
    if (old.kind >= 0) {
        copy_item(&bag[i], &old);
    } else {
        for (int k = i; k < bag_n - 1; k++) copy_item(&bag[k], &bag[k + 1]);
        bag_n--;
    }
    update_stats();
    sfx(800, 0.06, "square");
}

void drop_item(int i) {
    me.gold += bag[i].power * (bag[i].rarity + 1);    /* the crypt's ghosts pay for scrap */
    for (int k = i; k < bag_n - 1; k++) copy_item(&bag[k], &bag[k + 1]);
    bag_n--;
    say_key("sold");
}

void move_hero(void) {
    float dx = 0;
    float dy = 0;
    if (btn(LEFT)) { dx = -1; me.face = 3; }
    if (btn(RIGHT)) { dx = 1; me.face = 2; }
    if (btn(UP)) { dy = -1; me.face = 1; }
    if (btn(DOWN)) { dy = 1; me.face = 0; }
    float speed = me.swing > 0 ? 0.8 : 1.5;
    if (dx != 0 && dy != 0) speed *= 0.7;
    if (dx != 0 || dy != 0) me.anim++;
    if (free_at(me.x + dx * speed, me.y)) me.x += dx * speed;
    if (free_at(me.x, me.y + dy * speed)) me.y += dy * speed;
    if (cell((int)(me.x / T), (int)(me.y / T)) == STAIRS) {
        save_hero();
        state = 3;
        timer = 0;
        sfx(440, 0.3, "triangle");
    }
}

/* ---------------- the loop ---------------- */
void update(void) {
    timer++;
    if (message_timer > 0) message_timer--;
    if (state == 0) {
        if (btnp(A) || btnp(START)) {
            new_hero();
            start_floor();
        }
        if (btnp(B) && load("floor", 0) > 1) {
            new_hero();
            floor_no = load("floor", 1);
            me.level = load("level", 1);
            me.xp = load("xp", 0);
            me.gold = load("gold", 0);
            me.red = load("red", 3);
            me.blue = load("blue", 1);
            for (int i = 0; i < 3; i++) load_item(i, &worn[i]);
            state = 3;
            timer = 0;
        }
        return;
    }
    if (state == 7) {
        if (timer > 20 && (btnp(A) || btnp(START))) state = 1;
        return;
    }
    if (state == 4 || state == 5) {
        if (timer > 60 && (btnp(A) || btnp(START))) state = 0;
        return;
    }
    if (state == 3) {
        /* the camp: a merchant sells potions before the next floor */
        if (btnp(UP)) pick = 0;
        if (btnp(DOWN)) pick = 1;
        if (btnp(A)) {
            if (me.gold >= 25) {
                me.gold -= 25;
                if (pick == 0) me.red++;
                else me.blue++;
                sfx(900, 0.06, "square");
            } else {
                say_key("no_gold");
            }
        }
        if (btnp(B) || btnp(START)) {
            floor_no++;
            save_hero();
            start_floor();
        }
        return;
    }
    if (state == 2) {
        if (btnp(UP) && pick > 0) pick--;
        if (btnp(DOWN) && pick < bag_n - 1) pick++;
        if (btnp(A) && bag_n > 0) wear(pick);
        if (btnp(B) && bag_n > 0) {
            drop_item(pick);
            if (pick >= bag_n && pick > 0) pick--;
        }
        if (btnp(D) || btnp(START)) state = 1;
        return;
    }
    if (btnp(START)) {
        state = state == 6 ? 1 : 6;
        return;
    }
    if (state == 6) return;
    if (btnp(D)) {
        state = 2;
        pick = 0;
        return;
    }
    if (me.cool > 0) me.cool--;
    if (me.swing > 0) me.swing--;
    if (me.hurt > 0) me.hurt--;
    if (timer % 60 == 0 && me.mana < me.max_mana) me.mana++;
    move_hero();
    if (btn(A) && me.cool == 0) swing();
    if (btnp(B) && me.cool == 0) cast();
    if (btnp(C)) use_potion(true);
    for (int i = 0; i < nmobs; i++) {
        if (mobs[i].alive) think(&mobs[i]);
    }
    update_shots();
    pick_up();
    if (cell((int)(me.x / T), (int)(me.y / T)) == LAVA) hurt_me(10);
    for (int i = 0; i < MAX_FX; i++) {
        if (fxs[i].life > 0) fxs[i].life--;
    }
}

/* ---------------- drawing ---------------- */
void draw_map(void) {
    int cx = (int)cam_x;
    int cy = (int)cam_y;
    for (int ty = cy / T; ty <= (cy + VIEW_H) / T; ty++) {
        for (int tx = cx / T; tx <= (cx + SCREEN_W) / T; tx++) {
            int c = cell(tx, ty);
            int sx = tx * T - cx;
            int sy = ty * T - cy;
            if (c == WALL) {
                if (cell(tx, ty + 1) != WALL) spr(1, sx, sy);
                else rectfill(sx, sy, T, T, 32);
            }
            if (c == TORCH) spr((timer / 8) % 2 == 0 ? 2 : 3, sx, sy);
            if (c == FLOOR) spr(0, sx, sy);
            if (c == BONES) spr(6, sx, sy);
            if (c == STAIRS) spr(4, sx, sy);
            if (c == LAVA) spr(7, sx, sy);
        }
    }
}

void draw_world(void) {
    cam_x = me.x - SCREEN_W / 2;
    cam_y = me.y - VIEW_H / 2;
    if (cam_x < 0) cam_x = 0;
    if (cam_y < 0) cam_y = 0;
    if (cam_x > MW * T - SCREEN_W) cam_x = MW * T - SCREEN_W;
    if (cam_y > MH * T - VIEW_H) cam_y = MH * T - VIEW_H;
    cls(32);
    draw_map();
    int cx = (int)cam_x;
    int cy = (int)cam_y;
    for (int i = 0; i < MAX_FX; i++) {
        struct fx *f = &fxs[i];
        if (f->life != 0) spr(f->sprite, (int)f->x - 8 * f->size - cx, (int)f->y - 8 * f->size - cy, false, f->size, f->size);
    }
    for (int i = 0; i < MAX_LOOT; i++) {
        struct drop *d = &drops[i];
        if (!d->alive) continue;
        int s = d->what == -1 ? 30 : d->what == -2 ? 28 : d->what == -3 ? 29 : item_sprite(d->it.kind);
        spr(s, (int)d->x - 8 - cx, (int)d->y - 8 - cy);
        if (d->what == 0 && d->it.rarity > 0) circ((int)d->x - cx, (int)d->y - cy, 9, rarity_color(d->it.rarity));
    }
    for (int i = 0; i < nmobs; i++) {
        struct mob *m = &mobs[i];
        if (!m->alive) continue;
        int frame = (m->anim / 12) % 2;
        int s = m->kind == 0 ? 16 : m->kind == 1 ? 18 : m->kind == 2 ? 20 : 22;
        if (m->kind == 4) {
            spr(m->cool > 180 ? 42 : 40, (int)m->x - 16 - cx, (int)m->y - 24 - cy, false, 2, 2);
            continue;
        }
        if (m->hurt > 0 && m->hurt % 4 < 2) continue;
        spr(s + frame, (int)m->x - 8 - cx, (int)m->y - 10 - cy, me.x < m->x);
    }
    for (int i = 0; i < MAX_SHOTS; i++) {
        struct shot *s = &shots[i];
        if (s->life > 0) spr(s->mine ? 33 : 34, (int)s->x - 8 - cx, (int)s->y - 8 - cy);
    }
    if (me.hurt % 4 < 2) {
        int s = me.face == 1 ? 10 : me.face >= 2 ? 11 : 8 + (me.anim / 10) % 2;
        spr(s, (int)me.x - 8 - cx, (int)me.y - 10 - cy, me.face == 3);
    }
    if (me.swing > 5) {
        int sx = (int)(me.x + face_x() * 12) - 8 - cx;
        int sy = (int)(me.y + face_y() * 12) - 8 - cy;
        spr(32, sx, sy, me.face == 3);
    }
}

void bar(int x, int y, int value, int most, int color) {
    rect(x, y, 62, 7, 5);
    if (most > 0) rectfill(x + 1, y + 1, value * 60 / most, 5, color);
}

void draw_hud(void) {
    rectfill(0, VIEW_H, SCREEN_W, SCREEN_H - VIEW_H, 0);
    bar(4, VIEW_H + 3, me.hp, me.max_hp, 8);
    bar(4, VIEW_H + 12, me.mana, me.max_mana, 12);
    text(str(me.hp), 70, VIEW_H + 3, 7);
    spr(28, 96, VIEW_H + 2);
    text(str(me.red), 112, VIEW_H + 6, 7);
    spr(29, 124, VIEW_H + 2);
    text(str(me.blue), 140, VIEW_H + 6, 7);
    spr(30, 154, VIEW_H + 2);
    text(str(me.gold), 170, VIEW_H + 6, 10);
    int x = 214 + text(tr("level"), 214, VIEW_H + 3, 6);
    text(str(me.level), x + 4, VIEW_H + 3, 7);
    x = 214 + text(tr("floor"), 214, VIEW_H + 12, 6);
    text(str(floor_no), x + 4, VIEW_H + 12, 7);
    rect(270, VIEW_H + 13, 46, 4, 5);
    rectfill(271, VIEW_H + 14, me.xp * 44 / me.next, 2, 11);
    if (message_timer > 0) text(message, 6, 4, 10);
}

void panel(int y, int h) {
    rectfill(16, y, SCREEN_W - 32, h, 0);
    rect(16, y, SCREEN_W - 32, h, 25);
}

void draw_bag(void) {
    panel(16, 140);
    text(tr("bag"), 24, 22, 10);
    for (int i = 0; i < 3; i++) {
        int y = 36 + i * 12;
        text(tr(i == 0 ? "weapon" : i == 1 ? "armor" : "ring"), 24, y, 6);
        if (worn[i].kind >= 0) {
            int x = draw_name(&worn[i], 96, y);
            text(str(worn[i].power), x + 6, y, 7);
        }
    }
    for (int i = 0; i < bag_n; i++) {
        int y = 80 + i * 10;
        if (i == pick) text(">", 24, y, 10);
        int x = draw_name(&bag[i], 34, y);
        text(str(bag[i].power), x + 6, y, 7);
    }
    if (bag_n == 0) text(tr("bag_empty"), 34, 80, 5);
    text(tr("bag_keys"), 24, 146, 13);
}

void draw(void) {
    if (state == 0) {
        cls(0);
        for (int i = 0; i < 30; i++) spr(7, (i * 53) % SCREEN_W, 150 + (i % 3) * 10);
        panel(30, 100);
        text(tr("title"), 112, 40, 25);
        text(tr("tagline"), 26, 56, 7);
        text(tr("keys1"), 26, 76, 6);
        text(tr("keys2"), 26, 86, 6);
        text(tr("new"), 26, 106, 10);
        if (load("floor", 0) > 1) text(tr("continue"), 26, 116, 10);
        return;
    }
    draw_world();
    draw_hud();
    if (state == 2) draw_bag();
    if (state == 7) {
        panel(50, 44);
        int x = 26 + text(tr("floor"), 26, 58, 25);
        text(str(floor_no), x + 4, 58, 25);
        text(tr(floor_no == 4 ? "intro_king" : "intro"), 26, 70, 7);
        text(tr("press"), 26, 82, 10);
    }
    if (state == 3) {
        panel(30, 100);
        spr(12 + (timer / 30) % 2, 30, 40, false, 2, 2);
        text(tr("camp"), 70, 40, 10);
        text(tr("merchant"), 70, 54, 7);
        text((pick == 0 ? "> " : "  "), 40, 76, 10);
        text(tr("buy_red"), 58, 76, 8);
        text((pick == 1 ? "> " : "  "), 40, 88, 10);
        text(tr("buy_blue"), 58, 88, 12);
        text(tr("camp_keys"), 26, 112, 13);
    }
    if (state == 4) {
        panel(60, 40);
        text(tr("dead"), 26, 68, 8);
        text(tr("press"), 26, 84, 10);
    }
    if (state == 5) {
        panel(50, 56);
        text(tr("won"), 26, 58, 10);
        int x = 26 + text(tr("kills"), 26, 72, 7);
        text(str(me.kills), x + 4, 72, 7);
        text(tr("press"), 26, 90, 10);
    }
    if (state == 6) {
        panel(70, 20);
        text(tr("paused"), 136, 76, 10);
    }
}
