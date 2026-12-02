/* Rust Street - a side-scrolling beat 'em up for the KITE-32, written in KITE C.
   Three stages of a rusty old town. The street locks until every brawler is down, then "GO".
   Each stage ends with a boss.

   Arrows: walk (up and down move along the street's depth).  A: punch (press again for a combo).
   B: jump (A in the air: flying kick).  Walk into a brawler to grab: A knees, B throws.
   A+B together or C: a spinning special that costs a little health.  START: pause. */
#include "kite.h"

#define MAXF 12
#define MAXP 64
#define MAXI 10
#define MAXC 8
#define MAXS 8
#define MAXB 16
#define TOP 112
#define BOTTOM 172
#define GRAV 0.32

/* hero states */
#define H_FREE 0
#define H_ATTACK 1
#define H_JUMP 2
#define H_HURT 3
#define H_DOWN 4
#define H_GRAB 5
#define H_THROW 6
#define H_SPIN 7

/* foe states */
#define F_WAIT 0
#define F_APPROACH 1
#define F_WINDUP 2
#define F_STRIKE 3
#define F_RECOVER 4
#define F_HURT 5
#define F_AIR 6
#define F_DOWN 7
#define F_GRABBED 8
#define F_DEAD 9
#define F_ENTER 10

/* game states */
#define S_TITLE 0
#define S_PLAY 1
#define S_CLEAR 2
#define S_OVER 3
#define S_WON 4

struct hero {
    float x;
    float y;
    float z;
    float vx;
    float vz;
    int face;       /* 1 right, -1 left */
    int hp;
    int max_hp;
    int lives;
    int state;
    int timer;
    int attack;     /* 0 jab, 1 jab, 2 hook, 3 flying kick, 4 knee, 5 throw, 6 spin, 7 pipe */
    int step;       /* where we are in the punch combo */
    int gap;        /* frames since the last punch ended */
    bool queued;
    int serial;     /* every swing gets a number so it hits each brawler once */
    int invul;
    int pipe;       /* swings left in the pipe, 0 = none */
    int grab;       /* which foe we hold, -1 = none */
    int grab_t;
    int knees;
    int anim;
    int score;
    int kills;
};

struct foe {
    float x;
    float y;
    float z;
    float vx;
    float vz;
    int kind;       /* 0 thug, 1 knife, 2 heavy, 3 runner, 4-6 the bosses */
    int hp;
    int max_hp;
    int state;
    int timer;
    int face;
    int cool;
    int serial;     /* the last hero swing that hit us */
    int stagger;
    int anim;
    int flash;
    int side;
    int move;       /* bosses: 0 punch, 1 charge, 2 knife throw, 3 ground slam */
    int special;
    int id;
    bool thrown;
    bool hit_hero;
    bool alive;
};

struct crate {
    float x;
    float y;
    int hp;
    int holds;      /* 0 apple, 1 roast, 2 pipe */
    bool alive;
};

struct item {
    float x;
    float y;
    float z;
    float vz;
    int kind;
    bool alive;
};

struct shot {
    float x;
    float y;
    float vx;
    int kind;       /* 0 knife, 1 shock wave */
    int life;
};

struct bit {
    float x;
    float y;
    float z;
    float vx;
    float vz;
    int color;
    int life;
};

struct splat {
    float x;
    float y;
    int life;
};

struct hero h;
struct foe foes[MAXF];
struct crate crates[MAXC];
struct item items[MAXI];
struct shot shots[MAXS];
struct bit bits[MAXP];
struct splat splats[MAXB];
int order[32];
float order_y[32];

int state = S_TITLE;
int stage = 1;
int section = 0;
bool locked = false;
int pending = 0;
int go_t = 0;
int banner = 0;
int timer = 0;
int tick = 0;
int hitstop = 0;
int shake = 0;
int combo = 0;
int combo_t = 0;
int best = 0;
bool new_best = false;
bool paused = false;
float cam_x = 0;
int ox = 0;
int oy = 0;
int last_foe = -1;
int last_foe_t = 0;
int boss = -1;
int summoned = 0;
int star_x = 0;
int star_y = 0;
int star_t = 0;

/* per kind: thug, knife, heavy, runner, boss 1, boss 2, boss 3 */
int HP[] = {30, 24, 64, 22, 220, 200, 300};
float SPEED[] = {0.9, 1.05, 0.6, 1.6, 0.8, 1.3, 0.9};
int REACH[] = {20, 24, 24, 20, 28, 26, 30};
int DMG[] = {6, 9, 13, 5, 12, 10, 14};
int WINDUP[] = {18, 14, 28, 10, 22, 14, 24};
int SCORE[] = {100, 150, 300, 150, 3000, 4000, 6000};
int LYING[] = {170, 172, 174, 176, 178, 180, 182};
const char *NAME[] = {"thug", "knife", "heavy", "runner", "boss1", "boss2", "boss3"};

/* where the street locks in each stage (the camera's left edge) */
int LOCK[] = {200, 620, 1040, 1460};
/* who comes in each locked fight: digits are kinds, B is the stage's boss */
const char *WAVES[] = {
    "000", "0100", "01020", "B",
    "0113", "13023", "012133", "B",
    "02133", "121323", "0221313", "B"};
/* crates: an apple, a pipe, a roast, an apple, a pipe and a roast before the boss */
int CRATE_X[] = {330, 700, 900, 1150, 1330, 1560};
int CRATE_Y[] = {124, 158, 130, 150, 126, 160};
int CRATE_HOLDS[] = {0, 2, 1, 0, 2, 1};
int SKY[] = {25, 60, 20};
int SKY2[] = {30, 29, 9};
int FAR[] = {18, 17, 21};

/* ---------------------------------------------------------------- helpers */
float absf(float v) {
    return v < 0 ? -v : v;
}

float clampf(float v, float lo, float hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

int sign(float v) {
    return v < 0 ? -1 : 1;
}

/* Sound effects by name: a pitch, a length in seconds and a wave. */
void play(const char *name) {
    if (same(name, "punch")) {
        sfx(300, 0.07, "noise");
    } else if (same(name, "smash")) {
        sfx(140, 0.16, "noise");
    } else if (same(name, "swing")) {
        sfx(900, 0.05, "noise");
    } else if (same(name, "swing_pipe")) {
        sfx(300, 0.09, "saw");
    } else if (same(name, "hurt")) {
        sfx(220, 0.12, "square");
    } else if (same(name, "thud")) {
        sfx(90, 0.12, "triangle");
    } else if (same(name, "jump")) {
        sfx(300, 0.1, "square");
    } else if (same(name, "grab")) {
        sfx(200, 0.08, "triangle");
    } else if (same(name, "special")) {
        sfx(180, 0.4, "saw");
    } else if (same(name, "pickup")) {
        sfx(700, 0.2, "triangle");
    } else if (same(name, "crate")) {
        sfx(500, 0.1, "noise");
    } else if (same(name, "warn")) {
        sfx(440, 0.25, "square");
    } else if (same(name, "charge")) {
        sfx(120, 0.5, "saw");
    } else if (same(name, "go")) {
        sfx(660, 0.3, "square");
    } else if (same(name, "clear")) {
        sfx(520, 0.6, "triangle");
    } else if (same(name, "ko")) {
        sfx(80, 0.8, "noise");
    }
}

void add_bit(float x, float y, float z, float vx, float vz, int color) {
    for (int i = 0; i < MAXP; i++) {
        if (bits[i].life <= 0) {
            bits[i].x = x;
            bits[i].y = y;
            bits[i].z = z;
            bits[i].vx = vx;
            bits[i].vz = vz;
            bits[i].color = color;
            bits[i].life = 30 + randint(0, 20);
            return;
        }
    }
}

/* A hit: sparks always; blood only while the GORE switch is on. */
void impact(float x, float y, float z, int dir, bool bloody) {
    star_x = (int)x;
    star_y = (int)(y - z);
    star_t = 6;
    for (int i = 0; i < 6; i++) add_bit(x, y, z, dir * randint(5, 25) / 10.0, randint(10, 30) / 10.0, i % 2 == 0 ? 10 : 7);
    if (bloody && GORE) {
        for (int i = 0; i < 8; i++) add_bit(x, y, z, dir * randint(5, 30) / 10.0, randint(5, 35) / 10.0, i % 3 == 0 ? 52 : 8);
        for (int i = 0; i < MAXB; i++) {
            if (splats[i].life <= 0) {
                splats[i].x = x + dir * randint(6, 18);
                splats[i].y = y + randint(-3, 3);
                splats[i].life = 900;
                break;
            }
        }
    }
}

void add_item(float x, float y, int kind) {
    for (int i = 0; i < MAXI; i++) {
        if (!items[i].alive) {
            items[i].x = x;
            items[i].y = y;
            items[i].z = 12;
            items[i].vz = 2;
            items[i].kind = kind;
            items[i].alive = true;
            return;
        }
    }
}

void add_shot(float x, float y, float vx, int kind) {
    for (int i = 0; i < MAXS; i++) {
        if (shots[i].life <= 0) {
            shots[i].x = x;
            shots[i].y = y;
            shots[i].vx = vx;
            shots[i].kind = kind;
            shots[i].life = 140;
            return;
        }
    }
}

bool is_boss(struct foe *f) {
    return f->kind >= 4;
}

int foes_left(void) {
    int n = 0;
    for (int i = 0; i < MAXF; i++) {
        if (foes[i].alive && foes[i].state != F_DEAD) n++;
    }
    return n;
}

int attackers(void) {
    int n = 0;
    for (int i = 0; i < MAXF; i++) {
        struct foe *f = &foes[i];
        if (f->alive && !is_boss(f) && (f->state == F_APPROACH || f->state == F_WINDUP || f->state == F_STRIKE)) n++;
    }
    return n;
}

/* ---------------------------------------------------------------- setting up */
void spawn_foe(int kind, float x, float y) {
    for (int i = 0; i < MAXF; i++) {
        struct foe *f = &foes[i];
        if (!f->alive) {
            f->x = x;
            f->y = y;
            f->z = 0;
            f->vx = 0;
            f->vz = 0;
            f->kind = kind;
            f->max_hp = HP[kind] + (stage - 1) * (kind >= 4 ? 0 : 6);
            f->hp = f->max_hp;
            f->state = F_ENTER;
            f->timer = 0;
            f->face = x < h.x ? 1 : -1;
            f->cool = 30 + i * 12;
            f->serial = -1;
            f->stagger = 0;
            f->anim = 0;
            f->flash = 0;
            f->side = x < cam_x + 160 ? -1 : 1;
            f->move = 0;
            f->special = 120;
            f->thrown = false;
            f->hit_hero = false;
            f->alive = true;
            f->id = i;
            if (kind >= 4) boss = i;
            return;
        }
    }
}

void start_stage(void) {
    for (int i = 0; i < MAXF; i++) foes[i].alive = false;
    for (int i = 0; i < MAXI; i++) items[i].alive = false;
    for (int i = 0; i < MAXS; i++) shots[i].life = 0;
    for (int i = 0; i < MAXP; i++) bits[i].life = 0;
    for (int i = 0; i < MAXB; i++) splats[i].life = 0;
    for (int i = 0; i < MAXC; i++) {
        crates[i].alive = i < 6;
        if (i < 6) {
            crates[i].x = CRATE_X[i];
            crates[i].y = CRATE_Y[i];
            crates[i].hp = 2;
            crates[i].holds = CRATE_HOLDS[i];
        }
    }
    h.x = 60;
    h.y = 140;
    h.z = 0;
    h.vx = 0;
    h.vz = 0;
    h.face = 1;
    h.state = H_FREE;
    h.grab = -1;
    h.invul = 60;
    h.hp = h.hp + 30 > h.max_hp ? h.max_hp : h.hp + 30;
    cam_x = 0;
    section = 0;
    locked = false;
    pending = 0;
    go_t = 0;
    banner = 150;
    boss = -1;
    summoned = 0;
    last_foe = -1;
    state = S_PLAY;
    music(stage == 3 ? "foundry" : "street");
}

void new_game(void) {
    h.max_hp = 100;
    h.hp = 100;
    h.lives = 3;
    h.score = 0;
    h.kills = 0;
    h.pipe = 0;
    h.step = 0;
    h.serial = 0;
    stage = 1;
    new_best = false;
    combo = 0;
    start_stage();
}

void keep_best(void) {
    if (h.score > best) {
        best = h.score;
        new_best = true;
        save("best", best);
    }
}

/* ---------------------------------------------------------------- hits */
void foe_knock(struct foe *f, int dir, float speed) {
    f->state = F_AIR;
    f->vx = dir * speed;
    f->vz = 3.2;
    f->z = f->z + 1;
}

/* The hero's swing lands on f. */
void hit_foe(struct foe *f, int dmg, bool kd) {
    int dir = sign(f->x - h.x);
    if (h.state == H_SPIN || h.state == H_GRAB) dir = f->x < h.x ? -1 : 1;
    f->hp -= dmg;
    f->flash = 8;
    f->serial = h.serial;
    combo++;
    combo_t = 90;
    h.score += dmg * 10 + (combo > 1 ? combo * 10 : 0);
    hitstop = kd ? 6 : 3;
    if (shake < 3) shake = kd ? 6 : 3;
    last_foe = f->id;
    last_foe_t = 150;
    impact(f->x, f->y, f->z + 20, dir, kd || h.attack == 7);
    play(kd ? "smash" : "punch");
    if (f->hp <= 0) {
        f->hp = 0;
        foe_knock(f, dir, 2.6);
        return;
    }
    if (is_boss(f)) {
        /* bosses shrug off small hits; big ones add up to a stagger */
        f->stagger += dmg;
        if (kd && f->stagger >= 26) {
            f->stagger = 0;
            foe_knock(f, dir, 1.8);
        }
        return;
    }
    if (kd) {
        foe_knock(f, dir, 2.2);
    } else if (f->kind != 2 || f->state == F_HURT) {
        f->state = F_HURT;
        f->timer = 16;
        f->vx = dir * 0.8;
    }
}

bool hit_crates(float reach, bool around) {
    bool any = false;
    for (int i = 0; i < MAXC; i++) {
        struct crate *c = &crates[i];
        if (!c->alive) continue;
        float dx = c->x - h.x;
        if (!around && dx * h.face < -4) continue;
        if (absf(dx) > reach || absf(c->y - h.y) > 10) continue;
        c->hp--;
        any = true;
        impact(c->x, c->y, 8, h.face, false);
        play("crate");
        if (c->hp <= 0) {
            c->alive = false;
            add_item(c->x, c->y, c->holds);
            for (int k = 0; k < 8; k++) add_bit(c->x, c->y, 8, randint(-20, 20) / 10.0, randint(10, 30) / 10.0, 41);
        }
    }
    return any;
}

/* Check the hero's current swing against every brawler. Returns true if it hit someone. */
bool hero_hits(float reach, int dmg, bool kd, bool around) {
    bool any = false;
    for (int i = 0; i < MAXF; i++) {
        struct foe *f = &foes[i];
        if (!f->alive || f->serial == h.serial) continue;
        if (f->state == F_DEAD || f->state == F_DOWN || f->state == F_ENTER) continue;
        if (f->state == F_GRABBED && h.state != H_GRAB) continue;
        float dx = f->x - h.x;
        float wide = is_boss(f) ? 8 : 0;
        if (!around && dx * h.face < -4) continue;
        if (absf(dx) > reach + wide || absf(f->y - h.y) > 9 || absf(f->z - h.z) > 24) continue;
        hit_foe(f, dmg, kd);
        any = true;
    }
    if (hit_crates(reach, around)) any = true;
    return any;
}

void drop_pipe(void) {
    if (h.pipe > 0) {
        add_item(h.x, h.y, 2);
        h.pipe = 0;
    }
}

void release_grab(void) {
    if (h.grab >= 0) {
        struct foe *f = &foes[h.grab];
        if (f->state == F_GRABBED) {
            f->state = F_HURT;
            f->timer = 10;
        }
    }
    h.grab = -1;
}

/* A brawler (or a shot) hits the hero. */
void hurt_hero(int dmg, bool kd, int dir, bool bloody) {
    if (h.invul > 0 || h.state == H_DOWN || h.state == H_SPIN) return;
    h.hp -= dmg + (stage - 1) * 2;
    release_grab();
    combo = 0;
    hitstop = 5;
    shake = kd ? 10 : 5;
    impact(h.x, h.y, h.z + 20, dir, bloody);
    play("hurt");
    if (h.hp <= 0 || kd) {
        if (h.hp < 0) h.hp = 0;
        drop_pipe();
        h.state = H_DOWN;
        h.vz = 3;
        h.vx = dir * 2;
        h.z = h.z + 1;
        h.timer = 0;
    } else {
        h.state = H_HURT;
        h.timer = 18;
        h.vx = dir * 1.2;
    }
}

/* ---------------------------------------------------------------- the hero */
void start_attack(int which) {
    h.state = H_ATTACK;
    h.attack = which;
    h.timer = 0;
    h.queued = false;
    h.serial++;
    if (which < 7) play("swing");
    else play("swing_pipe");
}

int attack_length(int a) {
    if (a == 2) return 20;
    if (a == 7) return 22;
    return 12;
}

bool special_pressed(void) {
    return btnp(C) || (btn(A) && btnp(B)) || (btnp(A) && btn(B));
}

bool try_pickup(void) {
    for (int i = 0; i < MAXI; i++) {
        struct item *it = &items[i];
        if (!it->alive || it->z > 2) continue;
        if (absf(it->x - h.x) > 12 || absf(it->y - h.y) > 8) continue;
        it->alive = false;
        if (it->kind == 2) {
            h.pipe = 12;
        } else {
            h.hp += it->kind == 0 ? 25 : 60;
            if (h.hp > h.max_hp) h.hp = h.max_hp;
            h.score += 200;
        }
        play("pickup");
        return true;
    }
    return false;
}

void walk_hero(float speed) {
    float dx = 0;
    float dy = 0;
    if (btn(LEFT)) dx = -speed;
    if (btn(RIGHT)) dx = speed;
    if (btn(UP)) dy = -speed * 0.7;
    if (btn(DOWN)) dy = speed * 0.7;
    if (dx != 0) h.face = dx > 0 ? 1 : -1;
    h.x += dx;
    h.y += dy;
    if (dx != 0 || dy != 0) h.anim++;
    else h.anim = 0;
}

/* Walking into a brawler for a moment grabs them (not heavies or bosses). */
void try_grab(void) {
    int pushing = (btn(RIGHT) ? 1 : 0) - (btn(LEFT) ? 1 : 0);
    if (pushing == 0) {
        h.grab_t = 0;
        return;
    }
    for (int i = 0; i < MAXF; i++) {
        struct foe *f = &foes[i];
        if (!f->alive || f->kind == 2 || is_boss(f) || f->z > 0) continue;
        if (f->state != F_WAIT && f->state != F_APPROACH && f->state != F_WINDUP && f->state != F_HURT && f->state != F_RECOVER) continue;
        if ((f->x - h.x) * pushing < 0 || absf(f->x - h.x) > 15 || absf(f->y - h.y) > 6) continue;
        h.grab_t++;
        if (h.grab_t >= 8) {
            h.grab = i;
            h.state = H_GRAB;
            h.timer = 0;
            h.knees = 0;
            f->state = F_GRABBED;
            h.grab_t = 0;
            play("grab");
        }
        return;
    }
    h.grab_t = 0;
}

void throw_foe(void) {
    struct foe *f = &foes[h.grab];
    h.serial++;
    hit_foe(f, 12, true);
    f->vx = h.face * 3.6;
    f->vz = 3.6;
    f->thrown = true;
    h.grab = -1;
    h.state = H_THROW;
    h.timer = 16;
}

void hero_update(void) {
    if (h.invul > 0) h.invul--;
    if (h.state != H_ATTACK) h.gap++;
    if (h.gap > 24) h.step = 0;
    /* falling */
    if (h.z > 0) {
        h.z += h.vz;
        h.vz -= GRAV;
        if (h.z <= 0) {
            h.z = 0;
            h.vz = 0;
            if (h.state == H_JUMP) h.state = H_FREE;
            if (h.state == H_DOWN) {
                shake = 4;
                play("thud");
            }
        }
    }
    if (h.state == H_FREE) {
        walk_hero(1.4);
        if (special_pressed() && h.hp > 10) {
            h.hp -= 8;
            h.state = H_SPIN;
            h.timer = 0;
            h.serial++;
            play("special");
        } else if (btnp(A)) {
            if (!try_pickup()) {
                if (h.pipe > 0) start_attack(7);
                else start_attack(h.step);
            }
        } else if (btnp(B)) {
            h.state = H_JUMP;
            h.vz = 4.3;
            h.z = 0.5;
            h.attack = -1;
            h.vx = (btn(RIGHT) ? 1.6 : 0) - (btn(LEFT) ? 1.6 : 0);
            play("jump");
        } else {
            try_grab();
        }
    } else if (h.state == H_ATTACK) {
        h.timer++;
        int len = attack_length(h.attack);
        int from = h.attack == 2 ? 5 : h.attack == 7 ? 6 : 3;
        if (h.timer >= from && h.timer <= from + 3) {
            if (h.attack == 7) {
                if (hero_hits(34, 14, true, false) && h.timer == from) {
                    h.pipe--;
                    if (h.pipe <= 0) {
                        impact(h.x + h.face * 20, h.y, 20, h.face, false);
                        play("crate");
                    }
                }
            } else {
                hero_hits(h.attack == 2 ? 26 : 23, h.attack == 2 ? 10 : 5, h.attack == 2, false);
            }
        }
        if (btnp(A) && h.timer > 2) h.queued = true;
        if (h.timer >= len) {
            h.gap = 0;
            if (h.attack < 2) h.step = h.attack + 1;
            else h.step = 0;
            h.state = H_FREE;
            if (h.queued && h.attack < 2) start_attack(h.step);
        }
    } else if (h.state == H_JUMP) {
        h.x += h.vx;
        if (btnp(A) && h.attack < 0) {
            h.attack = 3;
            h.serial++;
            play("swing");
        }
        if (h.attack == 3) hero_hits(24, 11, true, false);
    } else if (h.state == H_HURT) {
        h.x += h.vx;
        h.vx *= 0.85;
        h.timer--;
        if (h.timer <= 0) h.state = H_FREE;
    } else if (h.state == H_DOWN) {
        if (h.z > 0) {
            h.x += h.vx;
        } else {
            h.timer++;
            if (h.timer == 50 && h.hp <= 0) {
                h.lives--;
                if (h.lives <= 0) {
                    state = S_OVER;
                    timer = 0;
                    music("-");
                    keep_best();
                    return;
                }
                h.hp = h.max_hp;
                h.invul = 120;
                play("pickup");
            }
            if (h.timer >= 60) {
                h.state = H_FREE;
                if (h.invul < 40) h.invul = 40;
            }
        }
    } else if (h.state == H_GRAB) {
        h.timer++;
        struct foe *f = &foes[h.grab];
        f->x = h.x + h.face * 13;
        f->y = h.y;
        f->face = -h.face;
        if (!f->alive || f->state != F_GRABBED) {
            h.grab = -1;
            h.state = H_FREE;
        } else if (btnp(B) || (btnp(A) && h.knees >= 2)) {
            throw_foe();
            play("smash");
        } else if (btnp(A)) {
            h.knees++;
            h.serial++;
            h.attack = 4;
            hit_foe(f, 7, false);
            if (f->hp > 0) {
                f->state = F_GRABBED;
            } else {
                h.grab = -1;
                h.state = H_FREE;
            }
        } else if (h.timer > 120 || (btn(LEFT) && h.face > 0) || (btn(RIGHT) && h.face < 0)) {
            release_grab();
            h.state = H_FREE;
        }
    } else if (h.state == H_THROW) {
        h.timer--;
        if (h.timer <= 0) h.state = H_FREE;
    } else if (h.state == H_SPIN) {
        h.timer++;
        if (h.timer == 16) h.serial++;
        if ((h.timer >= 6 && h.timer <= 12) || (h.timer >= 16 && h.timer <= 22)) hero_hits(34, 12, true, true);
        if (h.timer >= 30) {
            h.state = H_FREE;
            h.invul = 10;
        }
    }
    /* stay on the street and on the screen */
    h.y = clampf(h.y, TOP, BOTTOM);
    h.x = clampf(h.x, cam_x + 10, cam_x + 310);
}

/* ---------------------------------------------------------------- the brawlers */
void foe_strike_check(struct foe *f, int reach, int dmg, bool kd) {
    if (f->hit_hero) return;
    float dx = h.x - f->x;
    if (dx * f->face < -6 || absf(dx) > reach || absf(h.y - f->y) > 9 || h.z > 18) return;
    f->hit_hero = true;
    hurt_hero(dmg, kd, f->face, f->kind == 1 || f->kind == 5);
}

/* Bosses choose a special move now and then. */
void boss_choose(struct foe *f) {
    f->special--;
    if (f->special > 0) return;
    float dx = absf(h.x - f->x);
    if (f->kind == 4 && absf(h.y - f->y) < 18) {
        f->move = 1;    /* charge across the street */
    } else if (f->kind == 5 && dx > 60) {
        f->move = 2;    /* throw a knife */
    } else if (f->kind == 6) {
        f->move = 3;    /* slam the ground */
    } else {
        return;
    }
    f->state = F_WINDUP;
    f->timer = f->move == 1 ? 36 : f->move == 2 ? 16 : 40;
    f->special = 220 - stage * 20 + randint(0, 60);
    play("warn");
}

void foe_update(struct foe *f, int i) {
    if (f->flash > 0) f->flash--;
    float speed = SPEED[f->kind];
    /* falling or flying after a big hit or a throw */
    if (f->state == F_AIR) {
        f->x += f->vx;
        f->z += f->vz;
        f->vz -= GRAV;
        if (locked) f->x = clampf(f->x, cam_x + 6, cam_x + 314);
        if (f->thrown) {
            for (int k = 0; k < MAXF; k++) {
                struct foe *o = &foes[k];
                if (k == i || !o->alive || o->state == F_AIR || o->state == F_DEAD || o->state == F_DOWN || o->state == F_ENTER) continue;
                if (absf(o->x - f->x) < 14 && absf(o->y - f->y) < 10) {
                    h.serial++;
                    hit_foe(o, 10, true);
                }
            }
        }
        if (f->z <= 0) {
            f->z = 0;
            f->thrown = false;
            shake = shake < 3 ? 3 : shake;
            play("thud");
            if (f->hp <= 0) {
                f->state = F_DEAD;
                f->timer = 60;
                h.kills++;
                h.score += SCORE[f->kind];
                if (is_boss(f)) {
                    shake = 20;
                    hitstop = 20;
                    play("ko");
                    for (int k = 0; k < MAXF; k++) {
                        if (k != i && foes[k].alive && foes[k].state != F_DEAD) foe_knock(&foes[k], sign(foes[k].x - f->x), 2);
                        if (k != i) foes[k].hp = 0;
                    }
                }
            } else {
                f->state = F_DOWN;
                f->timer = is_boss(f) ? 30 : 45;
            }
        }
        return;
    }
    if (f->state == F_DEAD) {
        f->timer--;
        if (f->timer <= 0) {
            f->alive = false;
            if (i == boss) boss = -1;
        }
        return;
    }
    if (f->state == F_DOWN) {
        f->timer--;
        if (f->timer <= 0) {
            f->state = F_WAIT;
            f->cool = 40;
        }
        return;
    }
    if (f->state == F_GRABBED) return;
    if (f->state == F_HURT) {
        f->x += f->vx;
        f->vx *= 0.85;
        f->timer--;
        if (f->timer <= 0) {
            f->state = F_WAIT;
            f->cool = 20 + randint(0, 30);
        }
        return;
    }
    float dx = h.x - f->x;
    float dy = h.y - f->y;
    if (f->state == F_ENTER) {
        /* walk in from the side of the screen */
        f->face = dx > 0 ? 1 : -1;
        f->x += f->side < 0 ? speed : -speed;
        f->anim++;
        if (f->x > cam_x + 24 && f->x < cam_x + 296) f->state = F_WAIT;
        return;
    }
    if (f->state == F_WAIT) {
        /* circle around: hold a spot beside the hero until it's our turn */
        if (h.x < cam_x + 60) f->side = 1;
        if (h.x > cam_x + 260) f->side = -1;
        float tx = h.x + f->side * (52 + (i % 3) * 16);
        float ty = clampf(h.y + ((i % 3) - 1) * 14, TOP, BOTTOM);
        float mx = tx - f->x;
        float my = ty - f->y;
        bool moving = false;
        if (absf(mx) > 3) {
            f->x += sign(mx) * speed * 0.7;
            moving = true;
        }
        if (absf(my) > 2) {
            f->y += sign(my) * speed * 0.5;
            moving = true;
        }
        if (moving) f->anim++;
        f->face = dx > 0 ? 1 : -1;
        if (f->cool > 0) f->cool--;
        if (is_boss(f)) boss_choose(f);
        if (f->state != F_WAIT) return;
        int allowed = stage == 1 ? 1 : 2;
        if (f->cool <= 0 && (is_boss(f) || attackers() < allowed)) {
            f->state = F_APPROACH;
            f->timer = 0;
            f->move = 0;
        }
    } else if (f->state == F_APPROACH) {
        f->timer++;
        int reach = REACH[f->kind];
        float tx = h.x - sign(dx) * (reach - 6);
        float mx = tx - f->x;
        if (absf(mx) > 2) f->x += sign(mx) * speed;
        if (absf(dy) > 2) f->y += sign(dy) * speed * 0.7;
        f->face = dx > 0 ? 1 : -1;
        f->anim++;
        if (is_boss(f)) boss_choose(f);
        if (f->state != F_APPROACH) return;
        if (absf(dx) <= reach && absf(dy) < 6 && h.state != H_DOWN) {
            f->state = F_WINDUP;
            f->timer = WINDUP[f->kind] - (stage - 1) * 2;
        } else if (f->timer > 240 || h.state == H_DOWN) {
            f->state = F_WAIT;
            f->cool = 30;
        }
    } else if (f->state == F_WINDUP) {
        f->timer--;
        if (f->timer <= 0) {
            f->state = F_STRIKE;
            f->hit_hero = false;
            f->timer = 10;
            if (f->kind == 1 || f->kind == 5) f->vx = f->face * 2.6;   /* knives lunge */
            if (f->move == 1) {
                f->timer = 70;
                f->vx = f->face * 4.4;
                play("charge");
            }
            if (f->move == 2) {
                add_shot(f->x + f->face * 10, f->y, f->face * 3.6, 0);
                f->timer = 4;
                play("swing");
            }
            if (f->move == 3) {
                add_shot(f->x + 14, f->y, 2.8, 1);
                add_shot(f->x - 14, f->y, -2.8, 1);
                shake = 12;
                f->timer = 4;
                play("smash");
            }
            if (f->move == 0) play("swing");
        }
    } else if (f->state == F_STRIKE) {
        f->timer--;
        f->x += f->vx;
        f->vx *= f->move == 1 ? 1 : 0.8;
        if (f->move == 1) {
            foe_strike_check(f, 22, 16, true);
            if (f->x < cam_x + 16 || f->x > cam_x + 304) f->timer = 0;
            f->x = clampf(f->x, cam_x + 16, cam_x + 304);
        } else if (f->move == 0) {
            foe_strike_check(f, REACH[f->kind], DMG[f->kind], f->kind == 2 || is_boss(f));
        }
        if (f->timer <= 0) {
            f->state = F_RECOVER;
            f->vx = 0;
            f->timer = f->move == 1 ? 50 : f->move == 3 ? 36 : 22;
            if (f->kind == 3) f->vx = -f->face * 2;    /* runners hit and run */
        }
    } else if (f->state == F_RECOVER) {
        f->timer--;
        f->x += f->vx;
        f->vx *= 0.9;
        if (f->timer <= 0) {
            f->state = F_WAIT;
            f->cool = randint(50, 110) - stage * 12;
            if (is_boss(f)) f->cool = randint(20, 50);
        }
    }
    f->y = clampf(f->y, TOP, BOTTOM);
    if (locked && f->state != F_ENTER) f->x = clampf(f->x, cam_x + 8, cam_x + 312);
}

/* The last boss calls for help when hurt. */
void boss_summons(void) {
    if (boss < 0 || stage != 3) return;
    struct foe *b = &foes[boss];
    if (!b->alive || b->hp <= 0) return;
    if (summoned == 0 && b->hp * 3 < b->max_hp * 2) {
        summoned = 1;
        spawn_foe(0, cam_x - 20, 130);
        spawn_foe(3, cam_x + 340, 160);
        play("warn");
    } else if (summoned == 1 && b->hp * 3 < b->max_hp) {
        summoned = 2;
        spawn_foe(1, cam_x + 340, 126);
        spawn_foe(0, cam_x - 20, 158);
        play("warn");
    }
}

/* ---------------------------------------------------------------- the street */
void spawn_next(void) {
    const char *w = WAVES[(stage - 1) * 4 + section];
    int n = 0;
    while (w[n] != 0) n++;
    if (pending >= n) return;
    int most = stage + 1;
    if (foes_left() >= most) return;
    int k = w[pending] - 48;
    bool left = pending % 2 == 1;
    float y = TOP + 8 + (pending * 23) % (BOTTOM - TOP - 10);
    if (w[pending] == 66) {
        k = 3 + stage;
        left = false;
        y = 142;
        banner = 0;
    }
    spawn_foe(k, left ? cam_x - 20 : cam_x + 340, y);
    pending++;
}

void update_street(void) {
    if (!locked) {
        float target = h.x - 130;
        if (section < 4 && target > LOCK[section]) target = LOCK[section];
        if (target > cam_x) cam_x = target;
        if (section < 4 && cam_x >= LOCK[section] && h.x > LOCK[section] + 150) {
            locked = true;
            pending = 0;
            go_t = 0;
        }
        return;
    }
    spawn_next();
    const char *w = WAVES[(stage - 1) * 4 + section];
    int n = 0;
    while (w[n] != 0) n++;
    if (pending >= n && foes_left() == 0) {
        locked = false;
        section++;
        if (section >= 4) {
            state = S_CLEAR;
            timer = 0;
            music("-");
            play("clear");
        } else {
            go_t = 240;
            play("go");
        }
    }
}

void update_bits(void) {
    for (int i = 0; i < MAXP; i++) {
        struct bit *b = &bits[i];
        if (b->life <= 0) continue;
        b->life--;
        b->x += b->vx;
        b->z += b->vz;
        b->vz -= 0.25;
        if (b->z < 0) {
            b->z = 0;
            b->vz = 0;
            b->vx = 0;
            if (b->life > 12) b->life = 12;
        }
    }
    for (int i = 0; i < MAXB; i++) {
        if (splats[i].life > 0) splats[i].life--;
    }
    for (int i = 0; i < MAXI; i++) {
        struct item *it = &items[i];
        if (!it->alive || it->z <= 0) continue;
        it->z += it->vz;
        it->vz -= GRAV;
        if (it->z < 0) it->z = 0;
    }
    for (int i = 0; i < MAXS; i++) {
        struct shot *s = &shots[i];
        if (s->life <= 0) continue;
        s->life--;
        s->x += s->vx;
        if (s->x < cam_x - 20 || s->x > cam_x + 340) s->life = 0;
        bool reach = s->kind == 0 ? h.z < 20 : h.z < 8;
        if (absf(s->x - h.x) < 8 && absf(s->y - h.y) < 7 && reach && h.invul == 0 && h.state != H_DOWN) {
            hurt_hero(s->kind == 0 ? 8 : 12, s->kind == 1, sign(s->vx), s->kind == 0);
            s->life = 0;
        }
    }
    if (star_t > 0) star_t--;
}

void play_update(void) {
    if (btnp(START)) paused = !paused;
    if (paused) return;
    if (shake > 0) shake--;
    if (hitstop > 0) {
        hitstop--;
        return;
    }
    if (banner > 0) banner--;
    if (go_t > 0) go_t--;
    if (last_foe_t > 0) last_foe_t--;
    if (combo_t > 0) {
        combo_t--;
        if (combo_t == 0) combo = 0;
    }
    hero_update();
    if (state != S_PLAY) return;
    for (int i = 0; i < MAXF; i++) {
        if (foes[i].alive) foe_update(&foes[i], i);
    }
    boss_summons();
    update_bits();
    update_street();
}

void update(void) {
    tick++;
    timer++;
    if (state == S_TITLE) {
        if (timer == 1) best = load("best", 0);
        if (btnp(A) || btnp(START)) new_game();
        return;
    }
    if (state == S_PLAY) {
        play_update();
        return;
    }
    if (state == S_CLEAR) {
        update_bits();
        if (timer > 180) {
            if (stage == 3) {
                state = S_WON;
                timer = 0;
                save("won", load("won", 0) + 1);
                keep_best();
                music("-");
            } else {
                stage++;
                h.score += 2000;
                start_stage();
            }
        }
        return;
    }
    /* game over or won: back to the title */
    if (timer > 90 && (btnp(A) || btnp(START))) {
        state = S_TITLE;
        timer = 0;
    }
}

/* ---------------------------------------------------------------- drawing */
int col_hash(int c) {
    int v = (c * 37 + (c / 3) * 11 + 5) % 13;
    return v < 0 ? -v : v;
}

void draw_street(void) {
    int s = stage - 1;
    int cx = (int)cam_x;
    cls(SKY[s]);
    rectfill(0, 22, SCREEN_W, 20, SKY2[s]);
    /* far skyline, slower than the street: parallax */
    int far = (cx * 3 / 10) % 32;
    for (int i = 0; i < 12; i++) {
        int b = i + cx * 3 / 10 / 32;
        int hgt = 10 + col_hash(b) * 2;
        rectfill(i * 32 - far + ox, 40 - hgt + oy, 30, hgt, FAR[s]);
        if (col_hash(b + 3) > 8) rectfill(i * 32 - far + 6 + ox, 40 - hgt - 6 + oy, 4, 6, FAR[s]);
    }
    /* the buildings along the street */
    int base = 200 + s * 8;
    int c0 = cx / 16;
    for (int c = c0; c <= c0 + 20; c++) {
        int x = c * 16 - cx + ox;
        int v = col_hash(c);
        for (int r = 0; r < 4; r++) {
            int y = 40 + r * 16 + oy;
            int t = base;
            if (r < 3 && v % 3 != 0) t = base + 1;
            if (r == 1 && v == 4) t = base + 3;
            if (r == 3 && v % 5 == 0) t = base + 2;
            spr(t, x, y);
        }
        spr(196, x, 104 + oy);
        spr(196, x, 120 + oy);
        spr(199, x, 136 + oy);
        spr(197, x, 152 + oy);
        spr(c % 3 == 0 ? 198 : 197, x, 168 + oy);
    }
    /* lamp posts */
    for (int lx = (cx / 240) * 240 + 100; lx < cx + 360; lx += 240) {
        int x = lx - cx + ox;
        spr(195, x, 72 + oy);
        spr(204, x, 88 + oy);
        if (stage == 2 && (tick / 20) % 4 != 0) rectfill(x + 4, 75 + oy, 8, 1, 10);
    }
}

void shadow(float x, float y, int w) {
    rectfill((int)(x - cam_x) - w / 2 + ox, (int)y - 1 + oy, w, 3, 33);
}

void draw_hero(void) {
    if (h.invul > 0 && h.invul % 4 < 2 && h.state != H_DOWN) return;
    int sx = (int)(h.x - cam_x) - 8 + ox;
    int sy = (int)(h.y - h.z) - 32 + oy;
    bool flip = h.face < 0;
    if (h.state == H_DOWN && h.z <= 0 && h.timer < 50) {
        spr(168, sx - 8, (int)h.y - 15 + oy, flip, 2, 1);
        return;
    }
    int n = 0;
    if (h.state == H_FREE) {
        if (h.pipe > 0) n = 18;
        else if (h.anim > 0) n = 1 + (h.anim / 8) % 2;
    } else if (h.state == H_ATTACK) {
        n = h.attack == 7 ? 19 : h.attack == 2 ? 4 : 3;
        if (h.timer < 3) n = h.attack == 7 ? 18 : 0;
    } else if (h.state == H_JUMP) {
        n = h.attack == 3 ? 5 : 16;
    } else if (h.state == H_HURT || h.state == H_DOWN) {
        n = 6;
    } else if (h.state == H_GRAB) {
        n = 7;
    } else if (h.state == H_THROW) {
        n = 20;
    } else if (h.state == H_SPIN) {
        n = 17;
        flip = (h.timer / 4) % 2 == 0;
    }
    spr(n, sx, sy, flip, 1, 2);
}

void draw_foe(struct foe *f) {
    int sx = (int)(f->x - cam_x) + ox;
    int sy = (int)(f->y - f->z) + oy;
    bool flip = f->face < 0;
    if (f->state == F_DEAD && f->timer % 6 < 3) return;
    if (f->flash > 0 && f->flash % 4 < 2 && f->state != F_DEAD) return;
    if (f->state == F_WINDUP) sx += (f->timer % 4 < 2) ? 1 : -1;     /* a shake before the blow */
    if ((f->state == F_DOWN || f->state == F_DEAD) && f->z <= 0) {
        spr(LYING[f->kind], sx - 16, (int)f->y - 15 + oy, flip, 2, 1);
        return;
    }
    if (is_boss(f)) {
        int base = (12 + 3 * (f->kind - 4)) * 8;
        int k = 0;
        if (f->state == F_APPROACH || f->state == F_ENTER || (f->state == F_WAIT && f->anim % 20 < 10 && f->anim > 0)) k = (f->anim / 10) % 2;
        if (f->state == F_STRIKE || (f->state == F_WINDUP && f->move > 0)) k = 2;
        if (f->state == F_HURT || f->state == F_AIR || f->state == F_RECOVER) k = 3;
        spr(base + 2 * k, sx - 16, sy - 48, flip, 2, 3);
        if (f->state == F_WINDUP && f->move > 0 && (tick / 4) % 2 == 0) text("!", sx - 2, sy - 58, 8);
        return;
    }
    int row = f->kind + 2;
    int p = 0;
    if (f->state == F_APPROACH || f->state == F_ENTER || (f->state == F_WAIT && f->anim > 0)) p = 1 + (f->anim / 8) % 2;
    if (f->state == F_WINDUP) p = 4;
    if (f->state == F_STRIKE) p = 3;
    if (f->state == F_HURT || f->state == F_AIR || f->state == F_GRABBED) p = 5;
    spr(row * 16 + p, sx - 8, sy - 32, flip, 1, 2);
}

/* Draw people, crates and items from the back of the street to the front. */
void draw_things(void) {
    int n = 0;
    order[n] = -1;
    order_y[n] = h.y;
    n++;
    for (int i = 0; i < MAXF; i++) {
        if (foes[i].alive) {
            order[n] = i;
            order_y[n] = foes[i].y + 0.1;
            n++;
        }
    }
    for (int i = 0; i < MAXC; i++) {
        if (crates[i].alive) {
            order[n] = 100 + i;
            order_y[n] = crates[i].y;
            n++;
        }
    }
    for (int i = 0; i < MAXI; i++) {
        if (items[i].alive) {
            order[n] = 200 + i;
            order_y[n] = items[i].y - 0.5;
            n++;
        }
    }
    /* insertion sort by y */
    for (int i = 1; i < n; i++) {
        int k = order[i];
        float ky = order_y[i];
        int j = i - 1;
        while (j >= 0 && order_y[j] > ky) {
            order[j + 1] = order[j];
            order_y[j + 1] = order_y[j];
            j--;
        }
        order[j + 1] = k;
        order_y[j + 1] = ky;
    }
    for (int i = 0; i < n; i++) {
        int k = order[i];
        if (k == -1) {
            shadow(h.x, h.y, 12);
            draw_hero();
        } else if (k < 100) {
            shadow(foes[k].x, foes[k].y, is_boss(&foes[k]) ? 22 : 12);
            draw_foe(&foes[k]);
        } else if (k < 200) {
            struct crate *c = &crates[k - 100];
            spr(184, (int)(c->x - cam_x) - 8 + ox, (int)c->y - 16 + oy, c->hp < 2);
        } else {
            struct item *it = &items[k - 200];
            int bob = it->z > 0 ? (int)it->z : (tick / 15) % 2;
            spr(186 + it->kind, (int)(it->x - cam_x) - 8 + ox, (int)it->y - 14 - bob + oy);
        }
    }
}

void draw_effects(void) {
    for (int i = 0; i < MAXS; i++) {
        struct shot *s = &shots[i];
        if (s->life <= 0) continue;
        int x = (int)(s->x - cam_x) - 8 + ox;
        if (s->kind == 0) spr(189, x, (int)s->y - 26 + oy, s->vx < 0);
        else spr(190, x, (int)s->y - 15 + oy, (tick / 3) % 2 == 0);
    }
    for (int i = 0; i < MAXP; i++) {
        struct bit *b = &bits[i];
        if (b->life <= 0) continue;
        int x = (int)(b->x - cam_x) + ox;
        int y = (int)(b->y - b->z) + oy;
        if (b->life > 20) rectfill(x, y, 2, 2, b->color);
        else pset(x, y, b->color);
    }
    if (star_t > 0) spr(191, star_x - (int)cam_x - 8 + ox, star_y - 8 + oy);
}

void bar(int x, int y, int w, int value, int most, int color) {
    rectfill(x, y, w + 2, 6, 0);
    rect(x, y, w + 2, 6, 5);
    if (most > 0 && value > 0) rectfill(x + 1, y + 1, value * w / most, 4, color);
}

void draw_hud(void) {
    rectfill(0, 0, SCREEN_W, 21, 0);
    int x = 4 + text(tr("hero"), 4, 3, 10);
    bar(x + 4, 3, 80, h.hp, h.max_hp, h.hp * 3 < h.max_hp ? 8 : 11);
    for (int i = 0; i < h.lives; i++) spr(194, 4 + i * 10, 12);
    x = 40 + text(tr("score"), 40, 12, 6);
    text(str(h.score), x + 4, 12, 7);
    x = 130 + text(tr("best"), 130, 12, 6);
    text(str(best > h.score ? best : h.score), x + 4, 12, 10);
    if (h.pipe > 0) spr(188, 128, -8);
    if (combo > 1) {
        /* the combo counter, big and loud */
        text(str(combo), 9, 27, 0);
        int cx = 8 + text(str(combo), 8, 26, 10);
        text(tr("hits"), cx + 5, 27, 0);
        text(tr("hits"), cx + 4, 26, combo >= 8 ? 8 : 7);
    }
    if (boss >= 0 && foes[boss].alive && foes[boss].hp > 0) {
        struct foe *b = &foes[boss];
        rectfill(40, 170, 240, 10, 0);
        int nx = 44 + text(tr(NAME[b->kind]), 44, 172, 8);
        bar(nx + 6, 172, 234 - nx, b->hp, b->max_hp, 8);
    } else if (last_foe >= 0 && last_foe_t > 0 && foes[last_foe].alive) {
        struct foe *f = &foes[last_foe];
        text(tr(NAME[f->kind]), 216, 3, 6);
        bar(216, 12, 96, f->hp, f->max_hp, 9);
    }
    if (go_t > 0 && (tick / 15) % 2 == 0) {
        text(tr("go"), 262, 60, 10);
        spr(193, 290, 56);
    }
    if (banner > 0) {
        int w = text(tr("stage"), -400, 0, 0) + 12;
        rectfill(0, 58, SCREEN_W, 30, 0);
        int sx = 160 - w / 2;
        int nx = sx + text(tr("stage"), sx, 62, 10);
        text(str(stage), nx + 4, 62, 10);
        const char *nm = tr(stage == 1 ? "stage1" : stage == 2 ? "stage2" : "stage3");
        int nw = text(nm, -400, 0, 0);
        text(nm, 160 - nw / 2, 76, 7);
    }
    if (paused) {
        rectfill(120, 80, 80, 18, 0);
        int pw = text(tr("paused"), -400, 0, 0);
        text(tr("paused"), 160 - pw / 2, 85, 10);
    }
}

void center(const char *s, int y, int c) {
    int w = text(s, -400, 0, 0);
    text(s, 160 - w / 2, y, c);
}

void draw_title(void) {
    ox = 0;
    oy = 0;
    cam_x = tick / 2;
    stage = 1 + (tick / 600) % 3;
    draw_street();
    rectfill(4, 18, 312, 72, 0);
    rect(4, 18, 312, 72, 54);
    center(tr("title"), 26, 54);
    center(tr("title"), 25, 9);
    center(tr("tagline"), 40, 7);
    center(tr("keys1"), 56, 6);
    center(tr("keys2"), 66, 6);
    center(tr("keys3"), 76, 6);
    spr(0, 100, 136, false, 1, 2);
    spr(2 * 16 + 3, 190, 136, true, 1, 2);
    spr(4 * 16, 214, 140, true, 1, 2);
    rectfill(60, 96, 200, 26, 0);
    int x = 120 + text(tr("best"), 120, 100, 6);
    text(str(best), x + 4, 100, 10);
    if ((tick / 20) % 2 == 0) center(tr("start"), 112, 7);
}

void draw(void) {
    if (state == S_TITLE) {
        draw_title();
        return;
    }
    ox = 0;
    oy = 0;
    if (shake > 0) {
        ox = randint(-2, 2);
        oy = randint(-2, 2);
    }
    draw_street();
    if (GORE) {
        for (int i = 0; i < MAXB; i++) {
            if (splats[i].life > 0) spr(192, (int)(splats[i].x - cam_x) - 8 + ox, (int)splats[i].y - 13 + oy);
        }
    }
    draw_things();
    draw_effects();
    draw_hud();
    if (state == S_CLEAR) {
        rectfill(0, 70, SCREEN_W, 24, 0);
        center(tr("clear"), 78, 10);
    }
    if (state == S_OVER || state == S_WON) {
        rectfill(40, 50, 240, 80, 0);
        rect(40, 50, 240, 80, state == S_WON ? 10 : 8);
        if (state == S_WON) {
            center(tr("won1"), 58, 10);
            center(tr("won2"), 70, 7);
        } else {
            center(tr("over"), 62, 8);
        }
        int x = 110 + text(tr("score"), 110, 88, 6);
        text(str(h.score), x + 4, 88, 7);
        if (new_best) center(tr("new_best"), 100, 10);
        if (timer > 90) center(tr("again"), 116, 6);
    }
}
