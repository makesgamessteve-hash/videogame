/* Turbo Horizon - a road racing game for the KITE-32, written in KITE C.
   A championship over three tracks (coast, desert night, mountain snow), three laps each.
   The road is drawn the old arcade way: every road segment is projected onto the screen and
   filled in rows, from near to far; trees, signs and rival cars are scaled sprites.

   A or Up: accelerate.  B or Down: brake.  Left/Right: steer.  START: pause.
   Reach each checkpoint before the clock runs out. Points per race: 10 8 6 5 4 3 2 1. */
#include "kite.h"

#define NSEG 1700
#define SEGL 200
#define ROADW 1400
#define CAMH 1000
#define CAMD 0.84
#define PLAYERZ 840
#define DRAW 110
#define MAXSPEED 130
#define NCARS 7
#define LAPS 3
#define NPART 48
#define PI 3.14159265

/* the track */
float seg_curve[NSEG];
float seg_y[NSEG];          /* height at the start of each segment */
int seg_spr[NSEG];          /* scenery sprite cell, or -1 */
float seg_off[NSEG];        /* where it stands: road half-widths from the middle */
int nseg = 0;
float tlen = 0;
int sec[3][60] = {
    {40, 60, 40, 0, 0, 30, 80, 30, -3, 10, 30, 60, 30, 0, -10, 40, 80, 40, 4, 0, 30, 50, 30, 0, 25, 30, 60, 30, -5, -25,
     50, 80, 50, 2, 0, 30, 40, 30, -4, 15, 30, 60, 30, 0, -15, 40, 70, 40, 5, 0, 30, 50, 30, -2, 0, 40, 40, 40, 0, 0},
    {40, 60, 40, 0, 0, 40, 90, 40, 2, 20, 30, 60, 30, -6, 0, 30, 40, 30, 0, -20, 40, 60, 40, 6, 0, 30, 80, 30, 0, 30,
     30, 50, 30, -3, -30, 40, 60, 40, 4, 0, 30, 40, 30, -5, 0, 40, 60, 40, 0, 10, 30, 60, 30, 3, -10, 40, 40, 40, 0, 0},
    {40, 50, 40, 0, 0, 30, 40, 30, -5, 30, 30, 40, 30, 5, 20, 30, 50, 30, -6, -20, 40, 40, 40, 0, -30, 30, 60, 30, 6, 25,
     30, 40, 30, -4, -25, 30, 40, 30, 0, 40, 30, 50, 30, -6, 0, 30, 50, 30, 6, -40, 40, 40, 40, -3, 0, 40, 50, 40, 0, 0}};
/* colours per track: sky top, sky middle, sky low, far ground, hills, hill caps, grass, grass dark,
   rumble, rumble dark, road, road dark, lane, dust, sun, sea */
int theme[3][16] = {{50, 12, 51, 46, 45, 46, 47, 46, 8, 7, 36, 35, 7, 43, 10, 28},
                    {60, 61, 18, 40, 29, 18, 41, 40, 9, 33, 34, 33, 58, 42, 59, 60},
                    {49, 50, 51, 39, 37, 7, 7, 39, 8, 7, 35, 34, 10, 7, 59, 39}};
int scenery[3][3] = {{16, 18, 50}, {20, 22, 48}, {32, 34, 52}};
int hills[320];

/* where each segment landed on the screen this frame */
float p_x[DRAW + 1];
float p_y[DRAW + 1];
float p_w[DRAW + 1];
float p_s[DRAW + 1];
float p_clip[DRAW + 1];
bool p_ok[DRAW + 1];

struct car {
    float z;
    float x;
    float speed;
    float top;
    float tx;
    int lap;
    int livery;
    int who;
};

struct part {
    float x;
    float y;
    float vx;
    float vy;
    int life;
    int col;
};

struct car cars[NCARS];
int car_n[NCARS];           /* segment (from the camera) each car is in, or -1 */
struct part parts[NPART];
const char *NAMES[] = {"Vesna", "Okoro", "Lindqvist", "Marlowe", "Tanaka", "Ferro", "Quill"};
int LIVERY[] = {6, 8, 10, 12, 14, 6, 10};
int POINTS[] = {10, 8, 6, 5, 4, 3, 2, 1};
int pts[8];                 /* championship points, 7 is you */
int order[8];               /* finishing order of the last race (7 is you) */
int stand[8];               /* championship standings */

/* you */
float pz = 0;
float px = 0;
float speed = 0;
int lap = 0;
int lap_frames = 0;
int best_lap = 0;
int last_lap = 0;
int time_left = 0;
int checkpoint = 0;
int place = 8;
int gear = 1;
int steer = 0;
float bg_off = 0;

int race = 0;
int state = 0;              /* 0 title, 1 race intro, 2 countdown, 3 racing, 4 results, 5 standings,
                               6 champion, 7 championship lost, 8 time up, 9 paused */
int timer = 0;
int tick = 0;
int shake = 0;
int ox = 0;
int oy = 0;
const char *message = "";
int message_timer = 0;
int extend = 0;             /* frames a checkpoint gives */

/* ---------------- helpers ---------------- */
float absf(float v) {
    return v < 0 ? -v : v;
}

float wrapz(float z) {
    while (z >= tlen) z -= tlen;
    while (z < 0) z += tlen;
    return z;
}

/* signed distance from a to b along the loop */
float gap(float a, float b) {
    float d = b - a;
    if (d > tlen / 2) d -= tlen;
    if (d < -tlen / 2) d += tlen;
    return d;
}

int seg_at(float z) {
    return ((int)(wrapz(z) / SEGL)) % nseg;
}

void say_key(const char *key) {
    message = tr(key);
    message_timer = 100;
}

void burst(float x, float y, int n, int col, float power) {
    for (int k = 0; k < n; k++) {
        for (int i = 0; i < NPART; i++) {
            if (parts[i].life <= 0) {
                parts[i].x = x;
                parts[i].y = y;
                parts[i].vx = randint(-100, 100) * power / 100.0;
                parts[i].vy = -randint(20, 100) * power / 100.0;
                parts[i].life = randint(12, 28);
                parts[i].col = col;
                break;
            }
        }
    }
}

/* ---------------- building a track ---------------- */
void add_seg(float curve, float y) {
    if (nseg >= NSEG) return;
    seg_curve[nseg] = curve;
    seg_y[nseg] = y;
    seg_spr[nseg] = -1;
    seg_off[nseg] = 0;
    nseg++;
}

void add_road(int enter, int hold, int leave, float curve, float rise) {
    float y0 = nseg > 0 ? seg_y[nseg - 1] : 0;
    float y1 = y0 + rise * 100;
    int total = enter + hold + leave;
    for (int n = 0; n < total; n++) {
        float c = curve;
        if (n < enter) c = curve * (n * 1.0 / enter) * (n * 1.0 / enter);
        if (n >= enter + hold) {
            float p = (n - enter - hold) * 1.0 / leave;
            c = curve * (1 - p) * (1 - p);
        }
        add_seg(c, y0 + (y1 - y0) * (0.5 - cos(n * PI / total) / 2));
    }
}

void build_track(int t) {
    nseg = 0;
    for (int s = 0; s < 12; s++) {
        add_road(sec[t][s * 5] * 2 / 3, sec[t][s * 5 + 1] * 2 / 3, sec[t][s * 5 + 2] * 2 / 3, sec[t][s * 5 + 3], sec[t][s * 5 + 4]);
    }
    tlen = nseg * SEGL;
    /* scenery every few segments, chevrons on the outside of sharp bends */
    for (int i = 12; i < nseg; i += 4) {
        float c = seg_curve[i];
        if (absf(c) >= 3 && i % 16 == 0) {
            seg_spr[i] = c > 0 ? 36 : 38;
            seg_off[i] = c > 0 ? 1.45 : -1.45;
        } else if (randint(0, 9) < 7) {
            seg_spr[i] = scenery[t][randint(0, 2)];
            float side = randint(0, 1) == 0 ? -1 : 1;
            seg_off[i] = side * (1.5 + randint(0, 120) / 100.0);
        }
    }
    for (int x = 0; x < 320; x++) {
        float a = x * 2 * PI / 320;
        float h = 14 + 8 * sin(a * 2) + 5 * sin(a * 5 + 1) + 3 * sin(a * 11 + 2);
        if (t == 0) h = 6 + 4 * sin(a * 3) + 2 * sin(a * 7);
        if (t == 2) h = 26 + 12 * sin(a * 3) + 7 * absf(sin(a * 7 + 1)) * 2 - 6 * absf(sin(a * 13));
        hills[x] = (int)h;
    }
    /* a checkpoint every quarter lap, timed for a steady 55% of top speed */
    extend = (int)(tlen / 4 / (MAXSPEED * 0.55));
}

/* ---------------- a race ---------------- */
void start_race(void) {
    build_track(race);
    pz = 0;
    px = 0;
    speed = 0;
    lap = 0;
    lap_frames = 0;
    last_lap = 0;
    checkpoint = 0;
    best_lap = 0;
    if (race == 0) best_lap = load("best0", 0);
    if (race == 1) best_lap = load("best1", 0);
    if (race == 2) best_lap = load("best2", 0);
    time_left = extend + 240;
    shake = 0;
    for (int i = 0; i < NPART; i++) parts[i].life = 0;
    for (int i = 0; i < NCARS; i++) {
        cars[i].z = SEGL * 3 + (NCARS - 1 - i) * SEGL * 3;
        cars[i].x = i % 2 == 0 ? -0.45 : 0.45;
        cars[i].tx = cars[i].x;
        cars[i].speed = 0;
        /* rivals get faster race by race, and the leaders of the grid are the quickest */
        cars[i].top = MAXSPEED * (0.78 + race * 0.02 + (NCARS - 1 - i) * 0.01);
        cars[i].lap = 0;
        cars[i].livery = LIVERY[i];
        cars[i].who = i;
    }
    state = 1;
    timer = 0;
}

void new_championship(void) {
    for (int i = 0; i < 8; i++) pts[i] = 0;
    race = 0;
    start_race();
}

float progress(int who) {
    if (who == 7) return lap * tlen + pz;
    for (int i = 0; i < NCARS; i++)
        if (cars[i].who == who) return cars[i].lap * tlen + cars[i].z;
    return 0;
}

void rank(void) {
    place = 1;
    float me = progress(7);
    for (int i = 0; i < NCARS; i++)
        if (cars[i].lap * tlen + cars[i].z > me) place++;
}

/* sort 0..7 by a score, best first (the arrays are tiny) */
void sort_by_progress(void) {
    for (int i = 0; i < 8; i++) order[i] = i == 7 ? 7 : i;
    for (int i = 0; i < 8; i++)
        for (int j = i + 1; j < 8; j++)
            if (progress(order[j]) > progress(order[i])) {
                int t = order[i];
                order[i] = order[j];
                order[j] = t;
            }
}

void sort_standings(void) {
    for (int i = 0; i < 8; i++) stand[i] = i;
    for (int i = 0; i < 8; i++)
        for (int j = i + 1; j < 8; j++)
            if (pts[stand[j]] > pts[stand[i]] || (pts[stand[j]] == pts[stand[i]] && stand[j] == 7)) {
                int t = stand[i];
                stand[i] = stand[j];
                stand[j] = t;
            }
}

void finish_race(void) {
    sort_by_progress();
    for (int i = 0; i < 8; i++) pts[order[i]] += POINTS[i];
    sort_standings();
    state = 4;
    timer = 0;
    sfx(784, 0.5, "triangle");
}

void end_lap(void) {
    last_lap = lap_frames;
    if (best_lap == 0 || lap_frames < best_lap) {
        best_lap = lap_frames;
        if (race == 0) save("best0", best_lap);
        if (race == 1) save("best1", best_lap);
        if (race == 2) save("best2", best_lap);
        say_key("best_lap");
    }
    lap++;
    lap_frames = 0;
    if (lap >= LAPS) {
        finish_race();
        return;
    }
    if (lap == LAPS - 1 && message_timer < 50) say_key("final_lap");
    sfx(660, 0.3, "square");
}

void update_rivals(void) {
    for (int i = 0; i < NCARS; i++) {
        struct car *c = &cars[i];
        int s = seg_at(c->z);
        /* the same grip as yours: a bend of 6 cannot be held above 55% */
        float target = c->top;
        float bend = absf(seg_curve[s]) * 0.3;
        if (bend * c->top > MAXSPEED) target = MAXSPEED / bend;
        if (state != 3) target = 0;
        if (c->speed < target) c->speed += MAXSPEED / 240.0;
        else c->speed -= MAXSPEED / 300.0;
        if (c->speed < 0) c->speed = 0;
        /* look ahead for someone in the way and pick a free side */
        c->tx = c->tx * 0.98 + (c->x > 0 ? 0.3 : -0.3) * 0.02;
        for (int j = 0; j <= NCARS; j++) {
            if (j == i) continue;
            float oz = j == NCARS ? pz : cars[j].z;
            float oxx = j == NCARS ? px : cars[j].x;
            float d = gap(c->z, oz);
            if (d > 0 && d < SEGL * 5 && absf(oxx - c->x) < 0.4) {
                c->tx = oxx > 0 ? oxx - 0.55 : oxx + 0.55;
                if (d < SEGL * 1.2 && j < NCARS && cars[j].speed < c->speed) c->speed = cars[j].speed;
                if (d < SEGL * 1.2 && j == NCARS && speed < c->speed) c->speed = speed * 0.95;
            }
        }
        if (c->tx > 0.75) c->tx = 0.75;
        if (c->tx < -0.75) c->tx = -0.75;
        if (c->x < c->tx) c->x += 0.012;
        if (c->x > c->tx) c->x -= 0.012;
        float before = c->z;
        c->z = wrapz(c->z + c->speed);
        if (c->z < before - tlen / 2) c->lap++;
    }
}

void hit(int size) {
    shake = size;
    sfx(90, 0.25, "noise");
    burst(160, 160, 10, 10, 2.5);
}

void update_race(void) {
    float pct = speed / MAXSPEED;
    int s = seg_at(pz);
    float dx = pct / 18;
    steer = 0;
    if (btn(LEFT)) { px -= dx; steer = -1; }
    if (btn(RIGHT)) { px += dx; steer = 1; }
    px -= dx * pct * seg_curve[s] * 0.3;
    bg_off += seg_curve[s] * pct * 0.6;
    while (bg_off >= 320) bg_off -= 320;
    while (bg_off < 0) bg_off += 320;
    if (btn(A) || btn(UP)) speed += MAXSPEED / 300.0 * (1.6 - pct);
    else if (btn(B) || btn(DOWN)) speed -= MAXSPEED / 60.0;
    else speed -= MAXSPEED / 300.0;
    if ((px < -1 || px > 1) && speed > MAXSPEED / 4) {
        speed -= MAXSPEED / 120.0;
        if (tick % 3 == 0) burst(px < 0 ? 140 : 180, 172, 1, theme[race][13], 1.5);
        if (shake < 2) shake = 2;
        /* scenery is solid */
        int cell = seg_spr[s];
        if (cell >= 0 && absf(px - seg_off[s]) < 0.38) {
            speed = MAXSPEED / 5;
            pz = wrapz(pz - SEGL);
            px = px * 0.85;
            hit(14);
        }
    }
    if (px < -2.6) px = -2.6;
    if (px > 2.6) px = 2.6;
    if (speed < 0) speed = 0;
    if (speed > MAXSPEED) speed = MAXSPEED;
    /* rivals: running into the back of one slows you down and bumps you back */
    for (int i = 0; i < NCARS; i++) {
        float d = gap(pz, cars[i].z);
        if (d > 0 && d < SEGL * 0.9 && absf(cars[i].x - px) < 0.3 && speed > cars[i].speed) {
            speed = cars[i].speed * 0.8;
            pz = wrapz(cars[i].z - SEGL * 0.9);
            px += px < cars[i].x ? -0.08 : 0.08;
            hit(10);
        }
    }
    gear = 1 + (int)(pct * 5.5);
    if (gear > 5) gear = 5;
    if (tick % 9 == 0 && speed > 1) {
        float within = pct * 5.5 - (gear - 1);
        sfx(55 + gear * 12 + within * 40, 0.16, "saw");
    }
    float before = pz;
    pz = wrapz(pz + speed);
    lap_frames++;
    time_left--;
    if (pz < before - tlen / 2) {
        end_lap();
        if (state != 3) return;
    }
    int cp = (int)(pz / (tlen / 4));
    if (cp != checkpoint) {
        checkpoint = cp;
        time_left += extend;
        if (message_timer < 50) say_key("checkpoint");
        sfx(990, 0.15, "square");
    }
    update_rivals();
    rank();
    if (time_left <= 0) {
        time_left = 0;
        state = 8;
        timer = 0;
        sfx(110, 0.8, "saw");
    }
}

void update(void) {
    tick++;
    timer++;
    if (message_timer > 0) message_timer--;
    if (shake > 0) shake--;
    ox = shake > 0 ? randint(-shake, shake) / 3 : 0;
    oy = shake > 0 ? randint(-shake, shake) / 3 : 0;
    for (int i = 0; i < NPART; i++) {
        if (parts[i].life > 0) {
            parts[i].life--;
            parts[i].x += parts[i].vx;
            parts[i].y += parts[i].vy;
            parts[i].vy += 0.15;
        }
    }
    if (state == 0) {
        if (btnp(A) || btnp(START)) new_championship();
        return;
    }
    if (state == 1) {
        if (timer > 20 && (btnp(A) || btnp(START))) {
            state = 2;
            timer = 0;
        }
        return;
    }
    if (state == 2) {
        if (timer % 60 == 1) sfx(timer > 180 ? 880 : 440, 0.2, "square");
        if (timer > 180) {
            state = 3;
            timer = 0;
        }
        return;
    }
    if (state == 3) {
        if (btnp(START)) {
            state = 9;
            return;
        }
        update_race();
        return;
    }
    if (state == 9) {
        if (btnp(START)) state = 3;
        return;
    }
    if (timer < 30) return;
    if (state == 4 && btnp(A)) {
        state = 5;
        timer = 0;
    } else if (state == 5 && btnp(A)) {
        if (race < 2) {
            race++;
            start_race();
        } else if (stand[0] == 7) {
            state = 6;
            timer = 0;
            save("champs", load("champs", 0) + 1);
            if (pts[7] > load("best_pts", 0)) save("best_pts", pts[7]);
            sfx(1046, 0.8, "triangle");
        } else {
            state = 7;
            timer = 0;
        }
    } else if ((state == 6 || state == 7) && btnp(A)) {
        state = 0;
        timer = 0;
    } else if (state == 8) {
        if (btnp(A)) start_race();
        if (btnp(B)) state = 0;
    }
}

/* ---------------- drawing ---------------- */
void draw_sky(void) {
    rectfill(0, 0, 320, 40, theme[race][0]);
    rectfill(0, 40, 320, 30, theme[race][1]);
    rectfill(0, 70, 320, 110, theme[race][2]);
    if (race == 1) {
        for (int i = 0; i < 40; i++) pset((i * 97 + 13) % 320, (i * 37) % 70, (i + tick / 20) % 7 == 0 ? 6 : 7);
        circfill(250 - (int)bg_off / 8, 26, 9, theme[race][14]);
        circfill(254 - (int)bg_off / 8, 23, 8, theme[race][0]);
    } else {
        circfill(70 - (int)bg_off / 8, 30, 12, theme[race][14]);
    }
    int hor = 92 + oy;
    rectfill(0, hor, 320, 90, theme[race][3]);
    if (race == 0) rectfill(0, hor - 6, 320, 6, theme[race][15]);
    int off = (int)bg_off;
    for (int x = 0; x < 320; x++) {
        int h = hills[(x + off) % 320];
        if (race == 0 && x > 170) break; /* the sea on the right */
        if (race == 0 && x > 110) h = h * (170 - x) / 60;
        int top = hor - h - (race == 0 ? 6 : 0);
        line(x, top, x, hor - 1, theme[race][4]);
        if (race == 2 && h > 30) line(x, top, x, top + (h - 30) / 2, theme[race][5]);
    }
}

void row_fill(int y, float cx, float w, int i) {
    bool light = (i / 3) % 2 == 0;
    float r = w / 6;
    rectfill((int)(cx - w - r), y, (int)(2 * (w + r)) + 1, 1, light ? theme[race][8] : theme[race][9]);
    rectfill((int)(cx - w), y, (int)(2 * w) + 1, 1, light ? theme[race][10] : theme[race][11]);
    if (light) {
        float lw = w / 28 + 1;
        rectfill((int)(cx - w / 3 - lw / 2), y, (int)lw, 1, theme[race][12]);
        rectfill((int)(cx + w / 3 - lw / 2), y, (int)lw, 1, theme[race][12]);
    }
}

void draw_road(void) {
    float cam = wrapz(pz - PLAYERZ);
    int base = (int)(cam / SEGL);
    if (base >= nseg) base = nseg - 1;
    float frac = (cam - base * SEGL) / SEGL;
    int ps = seg_at(pz);
    float pf = (wrapz(pz) - ps * SEGL) / SEGL;
    float cam_y = CAMH + seg_y[ps] + (seg_y[(ps + 1) % nseg] - seg_y[ps]) * pf;
    float x = 0;
    float dx = -seg_curve[base] * frac;
    for (int n = 0; n <= DRAW; n++) {
        int i = (base + n) % nseg;
        float cz = (n - frac) * SEGL;
        p_ok[n] = cz > 20;
        if (cz < 20) cz = 20;
        float s = CAMD / cz;
        p_s[n] = s;
        p_x[n] = 160 - s * (px * ROADW - x) * 160 + ox;
        p_y[n] = 90 - s * (seg_y[i] - cam_y) * 90 + oy;
        p_w[n] = s * ROADW * 160;
        x += dx;
        dx += seg_curve[i];
    }
    float maxy = 180;
    for (int n = 0; n < DRAW; n++) {
        p_clip[n] = maxy;
        if (!p_ok[n]) continue;
        float y1 = p_y[n];
        float y2 = p_y[n + 1];
        if (y2 >= maxy || y2 >= y1) continue;
        int i = (base + n) % nseg;
        int top = (int)y2;
        if (top < 0) top = 0;
        int bottom = (int)(y1 < maxy ? y1 : maxy);
        if (bottom > top) {
            rectfill(0, top, 320, bottom - top, (i / 3) % 2 == 0 ? theme[race][6] : theme[race][7]);
            for (int y = top; y < bottom; y++) {
                float t = (y - y2) / (y1 - y2);
                row_fill(y, p_x[n + 1] + (p_x[n] - p_x[n + 1]) * t, p_w[n + 1] + (p_w[n] - p_w[n + 1]) * t, i);
            }
            /* the start line and the checkpoint banners */
            if (i == 0 || i == nseg / 4 || i == nseg / 2 || i == nseg * 3 / 4) {
                float w = p_w[n];
                int c = i == 0 ? 7 : 10;
                rectfill((int)(p_x[n] - w), bottom - 2, (int)(2 * w), 2, c);
                int ph = (int)(w * 0.9);
                rectfill((int)(p_x[n] - w * 1.15), bottom - ph, (int)(w / 20) + 1, ph, 37);
                rectfill((int)(p_x[n] + w * 1.12), bottom - ph, (int)(w / 20) + 1, ph, 37);
                rectfill((int)(p_x[n] - w * 1.15), bottom - ph, (int)(w * 2.3), (int)(w / 8) + 1, i == 0 ? 8 : 28);
            }
        }
        maxy = y2;
    }
    p_clip[DRAW] = maxy;
}

/* a scaled sprite standing on (x, y), cut off below clip (hills hide things) */
void billboard(int cell, int cw, int ch, float x, float y, float w, float clip) {
    float h = w * ch / cw;
    if (w < 2) return;
    float top = y - h;
    float vis = h;
    if (y > clip) vis = clip - top;
    if (vis < 1) return;
    sspr((cell % 8) * 16, (cell / 8) * 16, cw, (int)(ch * vis / h), (int)(x - w / 2), (int)top, (int)w, (int)vis);
}

void draw_things(void) {
    float cam = wrapz(pz - PLAYERZ);
    int base = (int)(cam / SEGL);
    float frac = (cam - base * SEGL) / SEGL;
    for (int k = 0; k < NCARS; k++) {
        float d = gap(cam, cars[k].z) + frac * SEGL;
        car_n[k] = d > 0 && d < (DRAW - 1) * SEGL ? (int)(d / SEGL) : -1;
    }
    for (int n = DRAW - 1; n > 0; n--) {
        if (!p_ok[n]) continue;
        int i = (base + n) % nseg;
        int cell = seg_spr[i];
        if (cell >= 0) {
            float w = 110000 * p_s[n];
            if (cell == 36 || cell == 38) w = w * 0.8;
            billboard(cell, 32, 32, p_x[n] + p_w[n] * seg_off[i], p_y[n], w, p_clip[n]);
        }
        for (int k = 0; k < NCARS; k++) {
            if (car_n[k] != n) continue;
            float d = gap(cam, cars[k].z) + frac * SEGL;
            float t = d / SEGL - n;
            float sx = p_x[n] + (p_x[n + 1] - p_x[n]) * t;
            float sy = p_y[n] + (p_y[n + 1] - p_y[n]) * t;
            float sw = p_w[n] + (p_w[n + 1] - p_w[n]) * t;
            float sc = p_s[n] + (p_s[n + 1] - p_s[n]) * t;
            billboard(cars[k].livery, 32, 16, sx + sw * cars[k].x, sy, 64000 * sc, p_clip[n]);
        }
    }
    /* your car */
    int bounce = speed > 5 && (tick / 3) % 2 == 0 ? 1 : 0;
    if (px < -1 || px > 1) bounce = speed > 5 ? randint(0, 2) : 0;
    sspr(steer < 0 ? 32 : steer > 0 ? 64 : 0, 0, 32, 16, 128 + ox, 145 - bounce + oy, 64, 32);
    for (int i = 0; i < NPART; i++)
        if (parts[i].life > 0) rectfill((int)parts[i].x, (int)parts[i].y, 2, 2, parts[i].col);
    if (race == 2)
        for (int i = 0; i < 50; i++) pset((i * 61 + tick * (1 + i % 3) / 2 + (int)bg_off) % 320, (i * 29 + tick * (2 + i % 2)) % 180, 7);
}

int draw_time(int frames, int x, int y, int c) {
    int m = frames / 3600;
    int s = (frames / 60) % 60;
    int cs = (frames % 60) * 100 / 60;
    x += text(str(m), x, y, c);
    x += text(s < 10 ? ":0" : ":", x, y, c);
    x += text(str(s), x, y, c);
    x += text(cs < 10 ? ".0" : ".", x, y, c);
    x += text(str(cs), x, y, c);
    return x;
}

void panel(int x, int y, int w, int h) {
    rectfill(x, y, w, h, 17);
    rect(x, y, w, h, 50);
}

void draw_hud(void) {
    panel(2, 2, 82, 22);
    int x = 6 + text(tr("lap"), 6, 5, 6);
    x += text(str(lap + 1 > LAPS ? LAPS : lap + 1), x + 4, 5, 7);
    text("/3", x + 4, 5, 6);
    x = 6 + text(tr("pos"), 6, 14, 6);
    x += text(str(place), x + 4, 14, place <= 3 ? 10 : 7);
    text("/8", x + 4, 14, 6);
    panel(124, 2, 72, 22);
    text(tr("time"), 130, 5, 6);
    int secs = (time_left + 59) / 60;
    int tc = secs <= 10 && (tick / 8) % 2 == 0 ? 8 : 10;
    text(str(secs), 150 - (secs >= 10 ? 8 : 4), 14, tc);
    panel(214, 2, 104, 22);
    draw_time(lap_frames, 218, 5, 7);
    x = 218 + text(tr("best"), 218, 14, 6);
    if (best_lap > 0) draw_time(best_lap, x + 4, 14, 11);
    /* the speedometer */
    circfill(292, 154, 22, 17);
    circ(292, 154, 22, 50);
    for (int k = 0; k <= 6; k++) {
        float a = PI * 0.8 + k * PI * 1.4 / 6;
        pset(292 + (int)(cos(a) * 19), 154 + (int)(sin(a) * 19), 6);
    }
    float a = PI * 0.8 + speed / MAXSPEED * PI * 1.4;
    line(292, 154, 292 + (int)(cos(a) * 17), 154 + (int)(sin(a) * 17), 8);
    int kmh = (int)(speed * 2.3);
    text(str(kmh), 292 - (kmh >= 100 ? 12 : kmh >= 10 ? 8 : 4), 162, 7);
    x = 272 + text(tr("gear"), 272, 128, 13);
    text(str(gear), x + 4, 128, 10);
    if (message_timer > 0) {
        int w = text(message, 0, -20, 0);
        rectfill(156 - w / 2, 40, w + 8, 12, 17);
        text(message, 160 - w / 2, 42, 10);
    }
}

const char *track_key(int t) {
    if (t == 0) return "track0";
    if (t == 1) return "track1";
    return "track2";
}

void centered(const char *s, int y, int c) {
    int w = text(s, 0, -20, 0);
    text(s, 160 - w / 2, y, c);
}

void draw_table(bool with_points) {
    for (int i = 0; i < 8; i++) {
        int who = with_points ? order[i] : stand[i];
        int y = 46 + i * 12;
        int c = who == 7 ? 10 : 7;
        text(str(i + 1), 76, y, 6);
        text(who == 7 ? tr("you") : NAMES[who], 96, y, c);
        if (with_points) {
            text("+", 196, y, 11);
            text(str(POINTS[i]), 206, y, 11);
        }
        text(str(pts[who]), 230, y, c);
    }
}

void draw(void) {
    if (state == 0) {
        if (tick / 240 % 3 != race || nseg == 0) {
            race = tick / 240 % 3;
            build_track(race);
        }
        pz = wrapz(pz + 40);
        draw_sky();
        draw_road();
        draw_things();
        panel(40, 20, 240, 120);
        centered(tr("title"), 30, 25);
        centered(tr("tagline"), 44, 7);
        text(tr("keys1"), 52, 60, 6);
        text(tr("keys2"), 52, 70, 6);
        for (int t = 0; t < 3; t++) {
            int x = 52 + text(tr(track_key(t)), 52, 88 + t * 10, 13);
            int b = load(t == 0 ? "best0" : t == 1 ? "best1" : "best2", 0);
            if (b > 0) draw_time(b, 180, 88 + t * 10, 11);
            else text("-", 180, 88 + t * 10, 5);
        }
        int x = 52 + text(tr("champs"), 52, 120, 13);
        text(str(load("champs", 0)), x + 4, 120, 10);
        if ((tick / 20) % 2 == 0) centered(tr("press_start"), 150, 10);
        return;
    }
    draw_sky();
    draw_road();
    draw_things();
    draw_hud();
    if (state == 1) {
        panel(60, 50, 200, 60);
        int x = 70 + text(tr("race"), 70, 58, 13);
        text(str(race + 1), x + 4, 58, 10);
        text("/3", x + 12, 58, 13);
        text(tr(track_key(race)), 70, 72, 25);
        text(tr("press"), 70, 94, 10);
    }
    if (state == 2) {
        int n = 3 - timer / 60;
        if (n > 0) {
            circfill(160, 80, 16, 17);
            text(str(n), 156, 76, 8 + (3 - n));
        }
    }
    if (state == 3 && timer < 60) centered(tr("go"), 76, 11);
    if (state == 4) {
        panel(60, 26, 200, 128);
        centered(tr("results"), 32, 25);
        draw_table(true);
    }
    if (state == 5) {
        panel(60, 26, 200, 128);
        centered(tr("standings"), 32, 25);
        draw_table(false);
        if (race == 2) centered(tr("final"), 144, 10);
    }
    if (state == 6) {
        panel(40, 50, 240, 70);
        centered(tr("champion"), 60, 10);
        centered(tr("champion2"), 76, 7);
        int x = 100 + text(tr("points"), 100, 92, 6);
        text(str(pts[7]), x + 4, 92, 10);
        centered(tr("press"), 106, 13);
    }
    if (state == 7) {
        panel(40, 50, 240, 70);
        centered(tr("lost"), 60, 8);
        int x = 100 + text(tr("place"), 100, 76, 7);
        for (int i = 0; i < 8; i++)
            if (stand[i] == 7) text(str(i + 1), x + 4, 76, 10);
        centered(tr("press"), 100, 13);
    }
    if (state == 8) {
        panel(60, 54, 200, 50);
        centered(tr("time_up"), 62, 8);
        centered(tr("retry"), 78, 7);
        centered(tr("quit"), 90, 7);
    }
    if (state == 9) {
        panel(110, 70, 100, 20);
        centered(tr("paused"), 76, 10);
    }
}
