/* Pitch Rush - five-a-side indoor football for the KITE-32, written in KITE C.
   Pick a team and win the knockout cup: quarter-final, semi-final, final. Two halves of two
   minutes; the ball plays off the walls; a draw goes to penalties.

   Arrows: run.  A: pass (with the ball) or slide tackle (without).  B: hold to power a shot, let go
   to shoot.  C: sprint.  START: pause. You always play the team-mate nearest the ball. */
#include "kite.h"

#define WW 640
#define FL 16
#define FR 624
#define FT 22
#define FB 162
#define CY 92
#define MOUTH 22
#define HALF 7200
#define NRB 120

/* ---------------- records ---------------- */
struct pl {
    float x;
    float y;
    float vx;
    float vy;
    float fx;     /* the way they face */
    float fy;
    float tx;     /* where they want to be */
    float ty;
    int stun;
    int slide;
    int think;
    int anim;
};
struct bit {
    float x;
    float y;
    float vx;
    float vy;
    int life;
    int col;
};

/* ---------------- teams ---------------- */
const char *TEAM_KEY[] = {"t0", "t1", "t2", "t3", "t4", "t5", "t6", "t7"};
const char *ABBR_KEY[] = {"a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7"};
/* speed, shooting, passing, tackling, keeper (1..10) */
int TS[8][5] = {{6, 6, 6, 6, 6}, {5, 4, 5, 5, 4}, {5, 5, 5, 5, 5}, {5, 6, 5, 6, 6},
                {6, 5, 6, 6, 5}, {7, 6, 6, 5, 6}, {6, 6, 6, 7, 7}, {7, 7, 7, 6, 6}};
int TCOL[] = {9, 8, 6, 12, 10, 61, 35, 11};      /* shirt colour for the map and the scoreboard */
const char *ROUND_KEY[] = {"r0", "r1", "r2"};

/* ---------------- state ---------------- */
struct pl P[10];          /* 0..4 your side (0 the keeper), 5..9 theirs (5 the keeper) */
struct bit bits[40];
float bx = 320;
float by = CY;
float bvx = 0;
float bvy = 0;
float bz = 0;
float bvz = 0;
int owner = -1;
int last = -1;            /* who kicked it last */
int nopick = 0;           /* frames before the last kicker may take it again */
int pass_to = -1;
int ctrl = 3;             /* the player you run */
int charge = 0;
int stamina = 100;
int side_team[2];
int dir[2];               /* +1 attacks to the right */
int sc[2];
int clock = 0;
int half = 1;
int phase = 0;            /* 0 kick-off, 1 play, 2 goal, 3 replay, 4 half time, 5 full time */
int kick_side = 0;
int scorer_side = 0;
int scorer = -1;
int hold = 0;             /* frames the owner has had the ball */
int paused = 0;

int state = 0;            /* 0 title, 1 the draw, 2 match, 3 penalties, 4 result, 5 cup won, 6 knocked out */
int tick = 0;
int timer = 0;
int shake = 0;
int flash = 0;
int my_team = 0;
int round_ = 0;
int teams[3][8];          /* who plays in each round, in draw order */
int goals[3][8];          /* their goals in that round */
int champion = -1;
int won_last = 0;
int total_goals = 0;
int cam = 0;

/* the replay of the last goal: ball and ten players, one picture every second frame */
int rb[NRB][22];
int rb_head = 0;
int rb_n = 0;
int rp_i = 0;

/* penalties */
int pk[2];
int pkn[2];
int pk_side = 0;
int pk_phase = 0;
int pk_aim = 0;           /* -1 high, 0 middle, 1 low */
int pk_dive = 0;
int pk_result = 0;        /* 1 scored, 2 saved, 3 missed */
int pk_t = 0;

/* ---------------- helpers ---------------- */
float absf(float v) {
    return v < 0 ? -v : v;
}

float clampf(float v, float lo, float hi) {
    return v < lo ? lo : v > hi ? hi : v;
}

float dist(float ax, float ay, float bx_, float by_) {
    float dx = ax - bx_;
    float dy = ay - by_;
    return sqrt(dx * dx + dy * dy);
}

int side_of(int i) {
    return i < 5 ? 0 : 1;
}

int stat(int side, int s) {
    return TS[side_team[side]][s];
}

float run_speed(int i) {
    return 1.0 + stat(side_of(i), 0) * 0.06;
}

/* the goal a side shoots at, and the one it defends */
float goal_x(int side) {
    return dir[side] > 0 ? FR : FL;
}

float own_x(int side) {
    return dir[side] > 0 ? FL : FR;
}

void centered(const char *s, int y, int c) {
    int w = text(s, 0, -20, 0);
    text(s, 160 - w / 2, y, c);
}

void panel(int x, int y, int w, int h) {
    rectfill(x, y, w, h, 17);
    rect(x, y, w, h, 50);
}

void burst(float x, float y, int n, int col) {
    for (int k = 0; k < n; k++) {
        for (int i = 0; i < 40; i++) {
            if (bits[i].life <= 0) {
                bits[i].x = x;
                bits[i].y = y;
                bits[i].vx = randint(-100, 100) / 40.0;
                bits[i].vy = -randint(30, 120) / 40.0;
                bits[i].life = randint(30, 70);
                bits[i].col = col;
                break;
            }
        }
    }
}

void whistle(void) {
    sfx(1900, 0.25, "square");
}

void roar(void) {
    sfx(140, 1.4, "noise");
    sfx(90, 1.6, "noise");
}

/* ---------------- setting up ---------------- */
void place_players(int kicker_side) {
    for (int i = 0; i < 10; i++) {
        int s = side_of(i);
        int r = i % 5;
        float own = own_x(s);
        float d = dir[s];
        float depth = r == 0 ? 8 : r <= 2 ? 110 : 230;
        if (r >= 3 && s == kicker_side) depth = 270;
        float y = r == 0 ? CY : (r % 2 == 1 ? CY - 36 : CY + 36);
        P[i].x = own + d * depth;
        P[i].y = y;
        P[i].vx = 0;
        P[i].vy = 0;
        P[i].fx = d;
        P[i].fy = 0;
        P[i].stun = 0;
        P[i].slide = 0;
        P[i].think = i;
        P[i].tx = P[i].x;
        P[i].ty = P[i].y;
    }
    /* the kicker stands on the spot */
    int k = kicker_side == 0 ? 3 : 8;
    P[k].x = 320 - dir[kicker_side] * 6;
    P[k].y = CY;
    bx = 320;
    by = CY;
    bvx = 0;
    bvy = 0;
    bz = 0;
    bvz = 0;
    owner = k;
    last = k;
    nopick = 0;
    pass_to = -1;
    hold = 0;
    if (kicker_side == 0) ctrl = k;
    else ctrl = 3;
}

void kick_off(int s) {
    kick_side = s;
    place_players(s);
    phase = 0;
    timer = 0;
    rb_n = 0;
    rb_head = 0;
}

int slot_of(int t) {
    for (int i = 0; i < 8; i++)
        if (teams[round_][i] == t) return i;
    return -1;
}

void start_match(void) {
    int s = slot_of(my_team);
    side_team[0] = my_team;
    side_team[1] = teams[round_][s % 2 == 0 ? s + 1 : s - 1];
    dir[0] = 1;
    dir[1] = -1;
    sc[0] = 0;
    sc[1] = 0;
    clock = 0;
    half = 1;
    stamina = 100;
    paused = 0;
    for (int i = 0; i < 40; i++) bits[i].life = 0;
    kick_off(0);
    state = 2;
    music("crowd");
}

int strength(int t) {
    return TS[t][0] + TS[t][1] + TS[t][2] + TS[t][3] + TS[t][4];
}

void new_cup(void) {
    /* the others from weakest to strongest; you meet them in that order */
    int o[7];
    int n = 0;
    for (int t = 0; t < 8; t++)
        if (t != my_team) o[n++] = t;
    for (int i = 0; i < 7; i++)
        for (int j = i + 1; j < 7; j++)
            if (strength(o[j]) < strength(o[i])) {
                int t = o[i];
                o[i] = o[j];
                o[j] = t;
            }
    int D[] = {-1, 0, 1, 2, 3, 5, 4, 6};
    for (int i = 0; i < 8; i++) {
        teams[0][i] = i == 0 ? my_team : o[D[i]];
        for (int r = 0; r < 3; r++) goals[r][i] = -1;
    }
    for (int r = 1; r < 3; r++)
        for (int i = 0; i < 8; i++) teams[r][i] = -1;
    round_ = 0;
    champion = -1;
    total_goals = 0;
    state = 1;
    timer = 0;
    music("title");
}

/* the other matches of a round, decided by strength and a little luck */
void play_others(void) {
    for (int i = 0; i < 8; i += 2) {
        int a = teams[round_][i];
        int b = teams[round_][i + 1];
        if (a < 0 || b < 0 || a == my_team || b == my_team) continue;
        int ga = randint(0, 2) + (strength(a) > strength(b) ? randint(0, 2) : 0);
        int gb = randint(0, 2) + (strength(b) > strength(a) ? randint(0, 2) : 0);
        if (ga == gb) {
            if (randint(0, strength(a) + strength(b)) < strength(a)) ga++;
            else gb++;
        }
        goals[round_][i] = ga;
        goals[round_][i + 1] = gb;
    }
}


void finish_round(void) {
    int s = slot_of(my_team);
    goals[round_][s] = sc[0];
    goals[round_][s % 2 == 0 ? s + 1 : s - 1] = sc[1];
    play_others();
    if (round_ < 2)
        for (int i = 0; i < 8; i += 2) {
            int a = teams[round_][i];
            int b = teams[round_][i + 1];
            if (a < 0) continue;
            int w = goals[round_][i] > goals[round_][i + 1] ? a : b;
            if (a == my_team || b == my_team) w = won_last ? my_team : (a == my_team ? b : a);
            teams[round_ + 1][i / 2] = w;
        }
}

/* ---------------- the replay ---------------- */
void record(void) {
    rb[rb_head][0] = (int)bx;
    rb[rb_head][1] = (int)(by - bz);
    for (int i = 0; i < 10; i++) {
        rb[rb_head][2 + i * 2] = (int)P[i].x;
        rb[rb_head][3 + i * 2] = (int)P[i].y;
    }
    rb_head = (rb_head + 1) % NRB;
    if (rb_n < NRB) rb_n++;
}

/* ---------------- kicking ---------------- */
void kick(int i, float tx, float ty, float speed, float lift) {
    float d = dist(bx, by, tx, ty);
    if (d < 1) d = 1;
    bvx = (tx - bx) / d * speed;
    bvy = (ty - by) / d * speed;
    bvz = lift;
    owner = -1;
    last = i;
    nopick = 12;
    hold = 0;
    sfx(120 + speed * 20, 0.06, "noise");
}

/* the best team-mate to pass to, looking along (fx, fy); -1 if nobody */
int pass_target(int i, float fx, float fy) {
    int s = side_of(i);
    int best = -1;
    float score = -9;
    for (int k = s * 5 + 1; k < s * 5 + 5; k++) {
        if (k == i) continue;
        float dx = P[k].x - P[i].x;
        float dy = P[k].y - P[i].y;
        float d = sqrt(dx * dx + dy * dy);
        if (d < 18 || d > 260) continue;
        float along = (dx * fx + dy * fy) / d;
        if (along < 0.2) continue;
        /* open: nobody of theirs close by */
        float open = 60;
        for (int o = (1 - s) * 5; o < (1 - s) * 5 + 5; o++) {
            float od = dist(P[o].x, P[o].y, P[k].x, P[k].y);
            if (od < open) open = od;
        }
        float v = along * 2 + open / 40 - d / 300 + dx * dir[s] / 400;
        if (v > score) {
            score = v;
            best = k;
        }
    }
    return best;
}

void pass_ball(int i, int k) {
    int s = side_of(i);
    float err = (10 - stat(s, 2)) * 1.6;
    float tx = P[k].x + P[k].vx * 10 + randint(-10, 10) * err / 10;
    float ty = P[k].y + P[k].vy * 10 + randint(-10, 10) * err / 10;
    kick(i, tx, ty, 3.4 + stat(s, 2) * 0.12, 0);
    pass_to = k;
}

void shoot(int i, float power, float aim_y) {
    int s = side_of(i);
    float err = (11 - stat(s, 1)) * 2.0 * (1.2 - power);
    float ty = aim_y + randint(-10, 10) * err / 10;
    kick(i, goal_x(s) + dir[s] * 10, ty, 4.2 + power * 4.0, power * 1.2);
    pass_to = -1;
}

/* ---------------- the human ---------------- */
void switch_player(void) {
    if (owner >= 1 && owner <= 4) {
        ctrl = owner;
        return;
    }
    if (pass_to >= 1 && pass_to <= 4 && owner < 0) {
        ctrl = pass_to;
        return;
    }
    float bd = dist(P[ctrl].x, P[ctrl].y, bx, by);
    for (int k = 1; k <= 4; k++) {
        float d = dist(P[k].x, P[k].y, bx, by);
        if (d < bd - 14) {
            bd = d;
            ctrl = k;
        }
    }
}

void human(void) {
    struct pl *p = &P[ctrl];
    float ax = 0;
    float ay = 0;
    if (btn(LEFT)) ax = -1;
    if (btn(RIGHT)) ax = 1;
    if (btn(UP)) ay = -1;
    if (btn(DOWN)) ay = 1;
    if (ax != 0 && ay != 0) {
        ax = ax * 0.71;
        ay = ay * 0.71;
    }
    bool sprint = btn(C) && stamina > 0 && (ax != 0 || ay != 0);
    if (sprint) stamina -= 1;
    else if (stamina < 100 && tick % 3 == 0) stamina++;
    float sp = run_speed(ctrl) * (sprint ? 1.28 : 1.0) * (owner == ctrl ? 0.84 : 1.0);
    if (p->stun > 0) {
        p->stun--;
        sp = 0.3;
    }
    if (p->slide > 0) {
        p->slide--;
        p->vx = p->fx * 2.7;
        p->vy = p->fy * 2.7;
        /* a clean slide takes the ball */
        if (owner >= 5 && dist(p->x, p->y, bx, by) < 10) {
            P[owner].stun = 30;
            owner = ctrl;
            last = ctrl;
            hold = 0;
            pass_to = -1;
            sfx(200, 0.1, "noise");
            shake = 4;
        }
        if (p->slide == 0) p->stun = 10;
    } else {
        p->vx = ax * sp;
        p->vy = ay * sp;
        if (ax != 0 || ay != 0) {
            p->fx = ax;
            p->fy = ay;
        }
    }
    if (owner == ctrl) {
        if (btnp(A)) {
            int k = pass_target(ctrl, p->fx, p->fy);
            if (k < 0) k = pass_target(ctrl, dir[0], 0);
            if (k >= 0) pass_ball(ctrl, k);
            else kick(ctrl, bx + p->fx * 60, by + p->fy * 60, 3.6, 0);
        }
        if (btn(B) && charge < 40) charge++;
        if (!btn(B) && charge > 0) {
            float aim = CY + ay * (MOUTH - 4);
            if (ay == 0) aim = CY + (p->y < CY ? 8 : -8);
            /* facing away from the goal: a hard clearance along the way you face */
            if (p->fx * dir[0] < -0.2) kick(ctrl, bx + p->fx * 100, by + p->fy * 100, 4 + charge * 0.1, 0.8);
            else shoot(ctrl, charge / 40.0, aim);
            charge = 0;
        }
    } else {
        charge = 0;
        if (btnp(A) && p->slide == 0 && p->stun == 0) {
            p->slide = 14;
            sfx(300, 0.08, "noise");
        }
    }
}

/* ---------------- the computer's players ---------------- */
void home_spot(int i) {
    int s = side_of(i);
    int r = i % 5;
    float d = dir[s];
    float own = own_x(s);
    /* how far up the pitch the ball is, seen from this side: 0 own goal .. 1 their goal */
    float u = (bx - own) * d / (FR - FL);
    bool ours = owner >= 0 && side_of(owner) == s;
    float depth = r <= 2 ? 0.14 + u * 0.45 : 0.36 + u * 0.5;
    if (ours) depth += 0.08;
    if (r >= 3 && !ours) depth -= 0.06;
    depth = clampf(depth, 0.06, 0.9);
    P[i].tx = own + d * depth * (FR - FL);
    float lane = r % 2 == 1 ? -1 : 1;
    P[i].ty = CY + lane * (r <= 2 ? 30 : 40) + (by - CY) * 0.35;
    /* defenders stay goal-side of the ball when the other side has it */
    if (r <= 2 && !ours && u < 0.5) {
        P[i].tx = bx + (own - bx) * 0.45;
        P[i].ty = CY + lane * 24 + (by - CY) * 0.5;
    }
}

void move_to(int i, float tx, float ty, float sp) {
    struct pl *p = &P[i];
    float dx = tx - p->x;
    float dy = ty - p->y;
    float d = sqrt(dx * dx + dy * dy);
    if (d < 2) {
        p->vx = p->vx * 0.6;
        p->vy = p->vy * 0.6;
        return;
    }
    if (d < sp) sp = d;
    p->vx = dx / d * sp;
    p->vy = dy / d * sp;
    p->fx = dx / d;
    p->fy = dy / d;
}

int nearest_to_ball(int s) {
    int best = -1;
    float bd = 99999;
    for (int k = s * 5 + 1; k < s * 5 + 5; k++) {
        if (P[k].stun > 0) continue;
        float d = dist(P[k].x, P[k].y, bx, by);
        if (d < bd) {
            bd = d;
            best = k;
        }
    }
    return best;
}

/* the team-mate nearest the ball after the chaser */
int cover_of(int s, int chaser) {
    int best = -1;
    float bd = 99999;
    for (int k = s * 5 + 1; k < s * 5 + 5; k++) {
        if (k == chaser || P[k].stun > 0) continue;
        float d = dist(P[k].x, P[k].y, bx, by);
        if (d < bd) {
            bd = d;
            best = k;
        }
    }
    return best;
}

void try_tackle(int i) {
    int s = side_of(i);
    int pct = 44 + (stat(s, 3) - 5) * 6 + round_ * 2;
    if (owner >= 0 && owner % 5 == 0) return;
    if (owner == ctrl) pct -= 10; /* you can dodge */
    if (randint(0, 99) < pct) {
        int victim = owner;
        owner = -1;
        bvx = (P[i].x - bx) * 0.15 + randint(-10, 10) / 20.0;
        bvy = (P[i].y - by) * 0.15 + randint(-10, 10) / 20.0;
        last = victim;
        nopick = 16;
        pass_to = -1;
        P[victim].stun = 18;
        sfx(180, 0.1, "noise");
    } else {
        P[i].stun = 14;
    }
    P[i].think = 12;
}

void ai_with_ball(int i) {
    int s = side_of(i);
    struct pl *p = &P[i];
    float gx = goal_x(s);
    float gd = absf(gx - p->x);
    /* who is in the way */
    float near = 999;
    int near_o = -1;
    for (int o = (1 - s) * 5; o < (1 - s) * 5 + 5; o++) {
        float d = dist(P[o].x, P[o].y, p->x, p->y);
        float ahead = (P[o].x - p->x) * dir[s];
        if (ahead > -6 && d < near) {
            near = d;
            near_o = o;
        }
    }
    if (hold > 6 && gd < 120 + stat(s, 1) * 6 && absf(p->y - CY) < 70) {
        float aim = CY + randint(-(MOUTH - 5), MOUTH - 5);
        shoot(i, 0.45 + stat(s, 1) * 0.05 + randint(0, 20) / 100.0, aim);
        return;
    }
    if (hold > 10 && near < 24) {
        int k = pass_target(i, dir[s], 0);
        if (k < 0) k = pass_target(i, 0, p->y < CY ? 1 : -1);
        if (k < 0) k = pass_target(i, 0, p->y < CY ? -1 : 1);
        if (k >= 0) {
            pass_ball(i, k);
            return;
        }
    }
    float ty = CY;
    if (near_o >= 0 && near < 40) ty = P[near_o].y > p->y ? p->y - 30 : p->y + 30;
    move_to(i, gx, clampf(ty, FT + 12, FB - 12), run_speed(i) * 0.92);
}

void ai_player(int i) {
    struct pl *p = &P[i];
    int s = side_of(i);
    p->slide = 0; /* a slide ends when you switch away */
    if (p->stun > 0) {
        p->stun--;
        p->vx = p->vx * 0.85;
        p->vy = p->vy * 0.85;
        return;
    }
    if (p->think > 0) p->think--;
    if (owner == i) {
        ai_with_ball(i);
        return;
    }
    bool ours = owner >= 0 && side_of(owner) == s;
    int chaser = nearest_to_ball(s);
    if (pass_to == i && owner < 0) {
        move_to(i, bx + bvx * 4, by + bvy * 4, run_speed(i));
        return;
    }
    /* your team-mates leave the chasing to you */
    if (s == 1 && i == chaser && !ours) {
        float sp = run_speed(i) * (1.06 + round_ * 0.01);
        move_to(i, bx + bvx * 3, by + bvy * 3, sp);
        if (owner >= 0 && p->think == 0 && dist(p->x, p->y, bx, by) < 10) try_tackle(i);
        return;
    }
    /* the next one covers: between the ball and the goal */
    if (s == 1 && !ours && i == cover_of(s, chaser)) {
        float gx = own_x(s);
        move_to(i, bx + (gx - bx) * 0.35, by + (CY - by) * 0.35, run_speed(i));
        if (owner >= 0 && p->think == 0 && dist(p->x, p->y, bx, by) < 10) try_tackle(i);
        return;
    }
    if (s == 0 && owner < 0 && i == chaser && dist(P[ctrl].x, P[ctrl].y, bx, by) > 60) {
        move_to(i, bx, by, run_speed(i));
        return;
    }
    if (s == 0 && owner >= 5 && i == chaser && i != ctrl && dist(p->x, p->y, bx, by) < 40) {
        /* help out: a team-mate closes down too */
        move_to(i, bx, by, run_speed(i) * 0.9);
        if (p->think == 0 && dist(p->x, p->y, bx, by) < 8) try_tackle(i);
        return;
    }
    if (p->think == 0 || p->tx == 0) {
        home_spot(i);
        p->think = 6;
    }
    move_to(i, p->tx, p->ty, run_speed(i) * 0.85);
}

void keeper(int i) {
    int s = side_of(i);
    struct pl *p = &P[i];
    float line = own_x(s) + dir[s] * 7;
    if (owner == i) {
        p->vx = 0;
        p->vy = 0;
        p->fx = dir[s]; /* hold it facing the pitch, never over the line */
        p->fy = 0;
        if (hold > 45) {
            int k = pass_target(i, dir[s], 0);
            if (k < 0) k = s * 5 + 1 + randint(0, 3);
            pass_ball(i, k);
        }
        return;
    }
    float ty = CY + (by - CY) * 0.6;
    float tx = line;
    /* a shot coming: go where it will cross the line */
    float toward = bvx * -dir[s];
    if (owner < 0 && toward > 1.5 && absf(line - bx) < 90) ty = by + bvy * absf((line - bx) / bvx);
    /* come out for a slow ball in the box */
    float sp2 = bvx * bvx + bvy * bvy;
    if (owner < 0 && absf(bx - line) < 44 && absf(by - CY) < 40 && sp2 < 4) {
        tx = bx;
        ty = by;
    }
    /* rush a dribbler who comes too close */
    if (owner >= 0 && side_of(owner) != s && absf(bx - line) < 40) {
        tx = bx;
        ty = by;
        if (p->think > 0) p->think--;
        if (p->think == 0 && dist(p->x, p->y, bx, by) < 10) {
            if (randint(0, 99) < 45 + stat(s, 4) * 4) {
                P[owner].stun = 20;
                owner = i;
                last = i;
                hold = 0;
                pass_to = -1;
                sfx(260, 0.12, "noise");
            }
            p->think = 20;
        }
        move_to(i, tx, ty, 1.1 + stat(s, 4) * 0.07);
        return;
    }
    ty = clampf(ty, CY - MOUTH - 10, CY + MOUTH + 10);
    move_to(i, tx, ty, 1.1 + stat(s, 4) * 0.07);
}

/* ---------------- the ball ---------------- */
void goal(int s) {
    sc[s]++;
    scorer_side = s;
    scorer = last;
    phase = 2;
    timer = 0;
    shake = 10;
    flash = 8;
    owner = -1;
    roar();
    burst(bx, by, 30, 10);
    burst(bx, by, 20, TCOL[side_team[s]]);
    if (s == 0) total_goals++;
}

void keeper_save(int i) {
    int s = side_of(i);
    float sp = sqrt(bvx * bvx + bvy * bvy);
    int pct = 56 + stat(s, 4) * 5 - (int)((sp - 5) * 12);
    if (randint(0, 99) < pct) {
        owner = i;
        last = i;
        pass_to = -1;
        bvx = 0;
        bvy = 0;
        bz = 0;
        sfx(260, 0.12, "noise");
    } else if (randint(0, 99) < 40) {
        /* a parry */
        bvx = -bvx * 0.4;
        bvy = (by < P[i].y ? -1.6 : 1.6);
        last = i;
        nopick = 6;
        sfx(320, 0.1, "triangle");
    }
}

void ball_update(void) {
    if (owner >= 0) {
        struct pl *p = &P[owner];
        bx = p->x + p->fx * 6;
        by = p->y + p->fy * 4 + 2;
        bz = 0;
        bvx = p->vx;
        bvy = p->vy;
        hold++;
        return;
    }
    bx += bvx;
    by += bvy;
    bz += bvz;
    bvz -= 0.12;
    if (bz <= 0) {
        bz = 0;
        bvz = bvz < -0.6 ? -bvz * 0.4 : 0;
    }
    float f = bz > 0 || bvx * bvx + bvy * bvy > 16 ? 0.993 : 0.976; /* a hard shot keeps its pace */
    bvx = bvx * f;
    bvy = bvy * f;
    if (nopick > 0) nopick--;
    /* the walls */
    if (by < FT) {
        by = FT;
        bvy = -bvy * 0.75;
        sfx(400, 0.04, "square");
    }
    if (by > FB) {
        by = FB;
        bvy = -bvy * 0.75;
        sfx(400, 0.04, "square");
    }
    bool mouth = by > CY - MOUTH && by < CY + MOUTH;
    if (bx < FL) {
        if (mouth && bz < 14) {
            goal(dir[0] < 0 ? 0 : 1);
            return;
        }
        bx = FL;
        bvx = -bvx * 0.75;
        sfx(400, 0.04, "square");
    }
    if (bx > FR) {
        if (mouth && bz < 14) {
            goal(dir[0] > 0 ? 0 : 1);
            return;
        }
        bx = FR;
        bvx = -bvx * 0.75;
        sfx(400, 0.04, "square");
    }
    float sp2 = bvx * bvx + bvy * bvy;
    /* keepers */
    for (int s = 0; s < 2; s++) {
        int k = s * 5;
        if (nopick > 0 && last == k) continue;
        float toward = bvx * -dir[s];
        if (dist(P[k].x, P[k].y, bx, by) < 7 + stat(s, 4) * 0.4 && bz < 12) {
            if (toward > 0.5) keeper_save(k);
            else if (sp2 < 6) {
                owner = k;
                last = k;
                pass_to = -1;
            }
            if (owner >= 0) return;
        }
    }
    /* outfield players: a hard shot can hit a defender */
    if (sp2 >= 12 && bz < 6 && last >= 0)
        for (int i = 0; i < 10; i++) {
            if (i % 5 == 0 || side_of(i) == side_of(last) || P[i].stun > 0) continue;
            if (dist(P[i].x, P[i].y, bx, by) < 6 && randint(0, 99) < 30) {
                bvx = -bvx * 0.35 + randint(-10, 10) / 10.0;
                bvy = -bvy * 0.35 + randint(-10, 10) / 10.0;
                last = i;
                nopick = 4;
                sfx(240, 0.08, "noise");
                break;
            }
        }
    for (int i = 0; i < 10; i++) {
        if (i % 5 == 0 || (nopick > 0 && i == last) || P[i].stun > 0) continue;
        if (bz > 8) continue;
        float d = dist(P[i].x, P[i].y, bx, by);
        if (d < 8 && (sp2 < 12 || pass_to == i || (d < 5 && sp2 < 30 && side_of(i) == side_of(last)))) {
            owner = i;
            last = i;
            pass_to = -1;
            hold = 0;
            return;
        }
    }
    if (sp2 < 0.01) {
        bvx = 0;
        bvy = 0;
    }
}

void move_players(void) {
    for (int i = 0; i < 10; i++) {
        struct pl *p = &P[i];
        p->x = clampf(p->x + p->vx, i % 5 == 0 ? FL + 3 : FL + 4, i % 5 == 0 ? FR - 3 : FR - 4);
        p->y = clampf(p->y + p->vy, FT + 2, FB - 2);
        if (absf(p->vx) + absf(p->vy) > 0.2) p->anim++;
    }
    /* players do not stand inside each other */
    for (int i = 0; i < 10; i++)
        for (int j = i + 1; j < 10; j++) {
            float dx = P[j].x - P[i].x;
            float dy = P[j].y - P[i].y;
            if (absf(dx) < 7 && absf(dy) < 7) {
                float d = sqrt(dx * dx + dy * dy);
                if (d < 0.1) {
                    dx = 1;
                    d = 1;
                }
                float push = (7 - d) / 2;
                P[i].x -= dx / d * push;
                P[i].y -= dy / d * push;
                P[j].x += dx / d * push;
                P[j].y += dy / d * push;
            }
        }
}

/* ---------------- penalties ---------------- */
void start_pens(void) {
    state = 3;
    pk[0] = 0;
    pk[1] = 0;
    pkn[0] = 0;
    pkn[1] = 0;
    pk_side = 0;
    pk_phase = 0;
    pk_t = 0;
    pk_aim = 0;
    pk_dive = 0;
    whistle();
}

int pens_winner(void) {
    for (int s = 0; s < 2; s++) {
        int o = 1 - s;
        int left_o = pkn[o] < 5 ? 5 - pkn[o] : 0;
        if (pkn[0] <= 5 && pkn[1] <= 5 && pk[s] > pk[o] + left_o) return s;
    }
    if (pkn[0] >= 5 && pkn[0] == pkn[1] && pk[0] != pk[1]) return pk[0] > pk[1] ? 0 : 1;
    return -1;
}

void end_match(int pens);

void update_pens(void) {
    pk_t++;
    if (pk_phase == 0) {
        if (pk_side == 0) {
            if (btn(UP)) pk_aim = -1;
            if (btn(DOWN)) pk_aim = 1;
            if (btnp(B) || btnp(A) || pk_t > 300) {
                pk_dive = randint(-1, 1);
                pk_phase = 1;
                pk_t = 0;
                sfx(200, 0.08, "noise");
            }
        } else {
            /* the kicker picks a side at once, and gives it away in the run-up */
            if (pk_t == 1) pk_aim = randint(-1, 1);
            if (btnp(UP)) pk_dive = -1;
            if (btnp(DOWN)) pk_dive = 1;
            if (pk_t > 70) {
                pk_phase = 1;
                pk_t = 0;
                sfx(200, 0.08, "noise");
            }
        }
        return;
    }
    if (pk_phase == 1) {
        if (pk_t >= 18) {
            int shooter = side_team[pk_side];
            if (pk_side == 1 && randint(0, 99) < 12 - TS[shooter][1]) pk_result = 3;
            else if (pk_aim == pk_dive && randint(0, 99) < 75) pk_result = 2;
            else pk_result = 1;
            if (pk_result == 1) {
                pk[pk_side]++;
                roar();
                burst(FR - 6, CY + pk_aim * 14, 12, 10);
            } else {
                sfx(110, 0.4, "saw");
            }
            pkn[pk_side]++;
            pk_phase = 2;
            pk_t = 0;
        }
        return;
    }
    if (pk_t > 60) {
        int w = pens_winner();
        if (w >= 0) {
            end_match(w);
            return;
        }
        pk_side = 1 - pk_side;
        pk_phase = 0;
        pk_t = 0;
        pk_aim = 0;
        pk_dive = 0;
    }
}

/* ---------------- a match ---------------- */
/* pens: the side that won the shoot-out, or -1 */
void end_match(int pens) {
    won_last = pens >= 0 ? (pens == 0 ? 1 : 0) : (sc[0] > sc[1] ? 1 : 0);
    finish_round();
    state = 4;
    timer = 0;
    music("title");
    int best = load("best", 0);
    int reached = won_last ? round_ + 2 : round_ + 1;
    if (reached > best) save("best", reached);
}

void update_match(void) {
    if (btnp(START) && (phase == 0 || phase == 1)) {
        paused = 1 - paused;
        return;
    }
    if (paused) return;
    for (int i = 0; i < 40; i++)
        if (bits[i].life > 0) {
            bits[i].life--;
            bits[i].x += bits[i].vx;
            bits[i].y += bits[i].vy;
            bits[i].vy += 0.06;
        }
    if (phase == 0) {
        for (int i = 0; i < 10; i++) {
            P[i].vx = 0;
            P[i].vy = 0;
        }
        if (timer == 1) whistle();
        if (timer > 50) {
            phase = 1;
            timer = 0;
        }
        return;
    }
    if (phase == 1) {
        switch_player();
        human();
        for (int i = 0; i < 10; i++) {
            if (i == ctrl) continue;
            if (i % 5 == 0) keeper(i);
            else ai_player(i);
        }
        move_players();
        ball_update();
        if (phase != 1) return;
        if (tick % 2 == 0) record();
        clock++;
        if (clock >= HALF) {
            whistle();
            sfx(1900, 0.6, "square");
            phase = half == 1 ? 4 : 5;
            timer = 0;
        }
        return;
    }
    if (phase == 2) {
        if (tick % 6 == 0) burst(randint(0, WW), 8, 2, randint(8, 14));
        if (timer > 110) {
            phase = 3;
            timer = 0;
            rp_i = 0;
        }
        return;
    }
    if (phase == 3) {
        rp_i++;
        if (rp_i / 2 >= rb_n || (timer > 10 && btnp(A))) kick_off(1 - scorer_side);
        return;
    }
    if (phase == 4) {
        if (timer > 120 || (timer > 30 && btnp(A))) {
            half = 2;
            clock = 0;
            dir[0] = -1;
            dir[1] = 1;
            kick_off(1);
        }
        return;
    }
    if (phase == 5) {
        if (timer > 120 || (timer > 30 && btnp(A))) {
            if (sc[0] == sc[1]) start_pens();
            else end_match(-1);
        }
    }
}

/* ---------------- the loop ---------------- */
void update(void) {
    tick++;
    timer++;
    if (shake > 0) shake--;
    if (flash > 0) flash--;
    if (state == 0) {
        randint(0, 9); /* the frames you wait stir the dice */
        if (btnp(LEFT)) {
            my_team = (my_team + 7) % 8;
            sfx(660, 0.05, "square");
        }
        if (btnp(RIGHT)) {
            my_team = (my_team + 1) % 8;
            sfx(660, 0.05, "square");
        }
        if (timer > 20 && (btnp(A) || btnp(START))) {
            new_cup();
            sfx(880, 0.15, "square");
        }
        return;
    }
    if (state == 1) {
        if (timer > 30 && (btnp(A) || btnp(START))) start_match();
        return;
    }
    if (state == 2) {
        update_match();
        return;
    }
    if (state == 3) {
        update_pens();
        return;
    }
    if (state == 4) {
        if (timer > 40 && btnp(A)) {
            if (!won_last) {
                state = 6;
                timer = 0;
            } else if (round_ == 2) {
                state = 5;
                timer = 0;
                champion = my_team;
                save("cups", load("cups", 0) + 1);
                roar();
                music("title");
            } else {
                round_++;
                state = 1;
                timer = 0;
            }
        }
        return;
    }
    if (state == 5) {
        if (tick % 4 == 0) burst(randint(20, 300), 0, 2, randint(8, 14));
        for (int i = 0; i < 40; i++)
            if (bits[i].life > 0) {
                bits[i].life--;
                bits[i].x += bits[i].vx;
                bits[i].y += bits[i].vy + 1;
            }
    }
    if ((state == 5 || state == 6) && timer > 90 && btnp(A)) {
        state = 0;
        timer = 0;
    }
}

/* ---------------- drawing ---------------- */
int team_cell(int side, int i) {
    if (i % 5 == 0) return 16 + side * 2;
    return side_team[side] * 2;
}

void draw_player(int i, int x, int y, int frame) {
    int s = side_of(i);
    int cell = team_cell(s, i) + frame;
    rectfill(x - 4, y + 3, 9, 2, 3);
    spr(cell, x - 8, y - 12, P[i].fx < 0);
}

void draw_pitch(void) {
    int ox = shake > 0 ? randint(-shake, shake) / 3 : 0;
    int oy = shake > 0 ? randint(-shake, shake) / 3 : 0;
    cls(27); /* the grass; the darker stripes go on top */
    /* the crowd and the boards */
    int bounce = phase == 2 || state == 5 ? (tick / 6) % 2 : 0;
    for (int x = -(cam % 16); x < 320; x += 16) {
        spr(22 + ((x + cam) / 16 + bounce) % 2, x + ox, -2 + oy - bounce);
        spr(22 + ((x + cam) / 16 + 1) % 2, x + ox, 166 + oy);
    }
    for (int k = 0; k < 9; k++) {
        int x = ((cam / 80) + k) * 80 - cam + ox;
        rectfill(x, 14 + oy, 80, 6, k % 3 == 0 ? 24 : k % 3 == 1 ? 28 : 57);
        rectfill(x, FB + 3 + oy, 80, 3, k % 3 == 0 ? 57 : k % 3 == 1 ? 24 : 28);
        rect(x, 14 + oy, 80, 6, 0);
    }
    /* grass in stripes */
    for (int k = 0; k < 10; k++) {
        int wx = ((cam / 40) + k) * 40;
        if (wx >= WW) break;
        if ((wx / 40) % 2 == 1) rectfill(wx - cam + ox, 20 + oy, 40, FB - 18, 3);
    }
    /* the lines */
    int L = FL - cam + ox;
    int R = FR - cam + ox;
    rect(L, FT - 2 + oy, FR - FL + 1, FB - FT + 5, 7);
    line(320 - cam + ox, FT - 2 + oy, 320 - cam + ox, FB + 2 + oy, 7);
    circ(320 - cam + ox, CY + oy, 26, 7);
    circfill(320 - cam + ox, CY + oy, 2, 7);
    rect(L, CY - 44 + oy, 64, 88, 7);
    rect(R - 63, CY - 44 + oy, 64, 88, 7);
    circfill(L + 48, CY + oy, 1, 7);
    circfill(R - 48, CY + oy, 1, 7);
    /* the goals */
    for (int s = 0; s < 2; s++) {
        int gx = s == 0 ? L - 12 : R;
        rectfill(gx, CY - MOUTH + oy, 12, MOUTH * 2, 34);
        for (int k = 0; k < MOUTH * 2; k += 4) line(gx, CY - MOUTH + k + oy, gx + 11, CY - MOUTH + k + oy, 37);
        for (int k = 0; k < 12; k += 4) line(gx + k, CY - MOUTH + oy, gx + k, CY + MOUTH + oy, 37);
        rectfill(s == 0 ? L - 1 : R - 1, CY - MOUTH - 2 + oy, 3, 3, 7);
        rectfill(s == 0 ? L - 1 : R - 1, CY + MOUTH + oy, 3, 3, 7);
    }
}

void draw_hud(void) {
    /* the scoreboard */
    panel(96, 0, 128, 13);
    int t0 = side_team[0];
    int t1 = side_team[1];
    rectfill(99, 3, 5, 7, TCOL[t0]);
    text(tr(ABBR_KEY[t0]), 106, 3, 7);
    text(str(sc[0]), 140, 3, 10);
    text("-", 152, 3, 6);
    text(str(sc[1]), 162, 3, 10);
    text(tr(ABBR_KEY[t1]), 174, 3, 7);
    rectfill(199, 3, 5, 7, TCOL[t1]);
    /* the clock: two minutes a half */
    panel(226, 0, 62, 13);
    int secs = clock / 60;
    int x = 230 + text(half == 1 ? "1." : "2.", 230, 3, 13);
    x += text(str(secs / 60), x + 4, 3, 7);
    x += text(secs % 60 < 10 ? ":0" : ":", x + 4, 3, 7);
    text(str(secs % 60), x + 4, 3, 7);
    /* the map of the whole pitch */
    panel(2, 0, 66, 16);
    for (int i = 0; i < 10; i++) {
        int c = i == ctrl ? 7 : TCOL[side_team[side_of(i)]];
        pset(4 + (int)(P[i].x / 10.3), 1 + (int)(P[i].y / 12.0), c);
    }
    pset(4 + (int)(bx / 10.3), 1 + (int)(by / 12.0), 10);
    rect(4 + cam * 62 / WW, 1, 31, 14, 13);
    /* stamina */
    rectfill(292, 4, 24, 4, 17);
    rectfill(292, 4, stamina * 24 / 100, 4, stamina > 30 ? 11 : 8);
}

void draw_match(void) {
    bool replay = phase == 3;
    float fbx = bx;
    float fby = by - bz;
    int ri = 0;
    if (replay) {
        int k = rp_i / 2;
        if (k >= rb_n) k = rb_n - 1;
        ri = (rb_head - rb_n + k + NRB * 2) % NRB;
        fbx = rb[ri][0];
        fby = rb[ri][1];
    }
    cam = (int)clampf(fbx - 160, 0, WW - 320);
    draw_pitch();
    for (int i = 0; i < 10; i++) {
        int x = (int)P[i].x;
        int y = (int)P[i].y;
        if (replay) {
            x = rb[ri][2 + i * 2];
            y = rb[ri][3 + i * 2];
        }
        int frame = (P[i].anim / 6) % 2;
        if (replay) frame = (rp_i / 8 + i) % 2;
        if (phase == 2 && side_of(i) == scorer_side) {
            frame = (tick / 5 + i) % 2;
            y -= (tick / 5 + i) % 3;
        }
        if (P[i].slide > 0 && !replay) {
            rectfill(x - cam - 6, y - 2, 12, 5, TCOL[side_team[side_of(i)]]);
            continue;
        }
        draw_player(i, x - cam, y, frame);
        if (i == ctrl && !replay && phase <= 1) {
            int ay = y - 18 - (tick / 8) % 2;
            line(x - cam - 2, ay, x - cam + 2, ay, 10);
            pset(x - cam, ay + 1, 10);
            if (charge > 0) {
                rectfill(x - cam - 8, y + 7, 16, 3, 17);
                rectfill(x - cam - 8, y + 7, charge * 16 / 40, 3, charge > 30 ? 8 : 10);
            }
        }
    }
    /* the ball and its shadow */
    if (!replay) circfill((int)bx - cam, (int)by + 2, 2, 3);
    circfill((int)fbx - cam, (int)fby, 2, 7);
    pset((int)fbx - cam - 1, (int)fby - 1, 6);
    for (int i = 0; i < 40; i++)
        if (bits[i].life > 0) rectfill((int)bits[i].x - cam, (int)bits[i].y, 2, 2, bits[i].col);
    draw_hud();
    if (flash > 0) rect(0, 0, 320, 180, 10);
    if (phase == 0) {
        panel(110, 60, 100, 18);
        centered(tr("kickoff"), 65, 10);
    }
    if (phase == 2) {
        int w = 60 + (timer < 20 ? (20 - timer) * 3 : 0);
        rectfill(160 - w, 70, w * 2, 24, 17);
        rect(160 - w, 70, w * 2, 24, 10);
        centered(tr("goal"), 74, (tick / 4) % 2 == 0 ? 10 : 9);
        centered(tr(scorer_side == 0 ? "scored_you" : "scored_them"), 84, 7);
    }
    if (replay) {
        if ((tick / 20) % 2 == 0) {
            int w = text(tr("replay"), 0, -20, 0);
            panel(306 - w, 150, w + 10, 16);
            text(tr("replay"), 311 - w, 154, 8);
        }
        text(tr("skip"), 6, 156, 6);
    }
    if (phase == 4 || phase == 5) {
        panel(80, 60, 160, 40);
        centered(tr(phase == 4 ? "halftime" : "fulltime"), 68, 10);
        int x = 130 + text(str(sc[0]), 130, 84, 7);
        text("-", x + 8, 84, 6);
        text(str(sc[1]), x + 24, 84, 7);
    }
    if (paused) {
        panel(110, 70, 100, 20);
        centered(tr("paused"), 76, 10);
    }
}

void draw_pens(void) {
    cam = WW - 320;
    draw_pitch();
    int kx = FR - 60 - cam;
    int gx = FR - cam;
    int ky = CY;
    /* the keeper of the side that is not shooting */
    int ks = 1 - pk_side;
    int dive = pk_phase >= 1 ? pk_dive : 0;
    int kpy = CY + (pk_phase >= 1 ? dive * (pk_t < 10 ? pk_t * 2 : 20) : 0);
    spr(team_cell(ks, 0) + (tick / 10) % 2, gx - 12, kpy - 12, true);
    int lean = pk_side == 1 && pk_phase == 0 && pk_t > 40 ? pk_aim * 3 : 0;
    spr(team_cell(pk_side, 1) + (pk_phase == 1 || (lean != 0 && (tick / 6) % 2 == 0) ? 1 : 0), kx - 18, ky - 12 + lean);
    float t = pk_phase == 0 ? 0 : pk_phase == 1 ? pk_t / 18.0 : 1;
    int ballx = kx + (int)((gx - kx + 4) * t);
    int bally = ky + (int)(pk_aim * 16 * t);
    if (pk_phase == 2 && pk_result == 2) ballx = gx - 16;
    if (pk_phase == 2 && pk_result == 3) bally = ky + pk_aim * 30 + (pk_aim == 0 ? -30 : 0);
    circfill(ballx, bally + 2, 2, 3);
    circfill(ballx, bally, 2, 7);
    panel(4, 22, 150, 40);
    text(tr("pens"), 10, 26, 10);
    for (int s = 0; s < 2; s++) {
        text(tr(ABBR_KEY[side_team[s]]), 10, 38 + s * 11, 7);
        text(str(pk[s]), 44, 38 + s * 11, 10);
        for (int k = 0; k < pkn[s] && k < 10; k++) circfill(64 + k * 8, 41 + s * 11, 2, 11);
    }
    for (int i = 0; i < 40; i++)
        if (bits[i].life > 0) {
            bits[i].life--;
            bits[i].x += bits[i].vx;
            bits[i].y += bits[i].vy;
            rectfill((int)bits[i].x - cam, (int)bits[i].y, 2, 2, bits[i].col);
        }
    panel(4, 148, 312, 18);
    if (pk_phase == 0) text(tr(pk_side == 0 ? "pk_shoot" : "pk_save"), 10, 153, 7);
    if (pk_phase == 2) text(tr(pk_result == 1 ? "pk_goal" : pk_result == 2 ? "pk_saved" : "pk_miss"), 10, 153, pk_result == 1 ? 10 : 8);
}

void draw_bars(int x, int y, int t) {
    const char *K[] = {"s0", "s1", "s2", "s3", "s4"};
    for (int s = 0; s < 5; s++) {
        text(tr(K[s]), x, y + s * 11, 6);
        rectfill(x + 70, y + s * 11 + 1, 60, 6, 17);
        rectfill(x + 70, y + s * 11 + 1, TS[t][s] * 6, 6, TS[t][s] >= 7 ? 11 : 10);
    }
}

void draw_title(void) {
    cam = (tick / 2) % (WW - 320);
    side_team[0] = my_team;
    side_team[1] = (my_team + 4) % 8;
    draw_pitch();
    panel(30, 24, 260, 134);
    centered(tr("title"), 30, 10);
    centered(tr("tagline"), 42, 13);
    text(tr("choose"), 44, 58, 6);
    spr(my_team * 2 + (tick / 10) % 2, 44, 70);
    text("<", 66, 74, 10);
    text(tr(TEAM_KEY[my_team]), 78, 74, 7);
    text(">", 270, 74, 10);
    draw_bars(54, 90, my_team);
    int x = 200 + text(tr("cups"), 200, 92, 13);
    text(str(load("cups", 0)), x + 6, 92, 10);
    int best = load("best", 0);
    if (best > 0) {
        text(tr("bestround"), 200, 104, 13);
        text(tr(best >= 4 ? "won" : ROUND_KEY[best - 1]), 200, 114, 7);
    }
    text(tr("keys1"), 38, 146, 5);
    if ((tick / 20) % 2 == 0) centered(tr("press"), 160, 10);
}

void draw_draw(void) {
    cls(17);
    centered(tr("cup"), 6, 10);
    for (int r = 0; r < 3; r++) {
        int n = r == 0 ? 8 : r == 1 ? 4 : 2;
        int x = 8 + r * 106;
        text(tr(ROUND_KEY[r]), x, 20, 13);
        for (int i = 0; i < n; i++) {
            int t = teams[r][i];
            int y = r == 0 ? 34 + (i / 2) * 28 + (i % 2) * 11 : r == 1 ? 39 + i * 28 - (i % 2) * 6 : 50 + i * 56 - (i % 2) * 22;
            if (i % 2 == 0) {
                int h = r == 0 ? 22 : r == 1 ? 39 : 67;
                rect(x - 3, y - 3, 96, h, 1);
            }
            if (t < 0) {
                text("?", x + 8, y, 5);
                continue;
            }
            rectfill(x, y, 4, 8, TCOL[t]);
            text(tr(ABBR_KEY[t]), x + 8, y, t == my_team ? 10 : 7);
            if (goals[r][i] >= 0) text(str(goals[r][i]), x + 80, y, 6);
        }
    }
    if (state != 1) return;
    int opp = -1;
    int s = slot_of(my_team);
    if (s >= 0) opp = teams[round_][s % 2 == 0 ? s + 1 : s - 1];
    panel(30, 142, 260, 36);
    int x = 38 + text(tr("next"), 38, 146, 13);
    text(tr(ROUND_KEY[round_]), x + 6, 146, 10);
    if (opp >= 0) {
        x = 38 + text(tr("vs"), 38, 157, 13);
        text(tr(TEAM_KEY[opp]), x + 6, 157, 7);
    }
    if ((tick / 20) % 2 == 0) {
        int w = text(tr("press"), 0, -20, 0);
        text(tr("press"), 282 - w, 168, 10);
    }
}

void draw(void) {
    if (state == 0) {
        draw_title();
        return;
    }
    if (state == 1) {
        draw_draw();
        return;
    }
    if (state == 2) {
        draw_match();
        return;
    }
    if (state == 3) {
        draw_pens();
        return;
    }
    if (state == 4) {
        draw_draw();
        panel(50, 50, 220, 60);
        centered(tr(won_last ? "win" : "lose"), 58, won_last ? 10 : 8);
        int x = 110 + text(tr(ABBR_KEY[side_team[0]]), 110, 76, 7);
        x += text(str(sc[0]), x + 8, 76, 10);
        x += text("-", x + 16, 76, 6);
        x += text(str(sc[1]), x + 24, 76, 10);
        text(tr(ABBR_KEY[side_team[1]]), x + 32, 76, 7);
        if (timer > 40) centered(tr("press"), 94, 13);
        return;
    }
    if (state == 5) {
        cam = 0;
        draw_pitch();
        for (int i = 0; i < 40; i++)
            if (bits[i].life > 0) rectfill((int)bits[i].x, (int)bits[i].y, 2, 2, bits[i].col);
        panel(50, 40, 220, 96);
        sspr(24 % 8 * 16, 24 / 8 * 16, 32, 32, 128, 46 + (tick / 10) % 2, 64, 64);
        centered(tr("champions"), 112, 10);
        int x = 110 + text(tr("cups"), 110, 124, 13);
        text(str(load("cups", 0)), x + 6, 124, 10);
        return;
    }
    cls(17);
    centered(tr("out"), 70, 8);
    centered(tr(ROUND_KEY[round_]), 84, 7);
    if (timer > 90) centered(tr("press"), 110, 13);
}
