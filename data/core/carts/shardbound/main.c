/* Shardbound - a turn-based adventure for the KITE-32, written in KITE C.
   Three friends from Brindle set out to gather the three shards of the Dawn Crystal and seal the
   Hollow King in his Spire. Walk the land, fight in turn order by speed, buy gear, rest at inns.

   Arrows: walk (hold B to run).  A: talk, choose.  B: back.  START: party menu.
   In battle: Attack, Skill (costs MP), Item, Defend (half damage) or Run.
   Fire, ice, bolt and holy hit some monsters twice as hard. Poison and sleep wear you down.
   The text lives in cart.json; tools/carts/shardbound_strings.py writes it and the dialogue table below. */
#include "kite.h"

#define ST_TITLE 0
#define ST_WALK 1
#define ST_DLG 2
#define ST_MENU 3
#define ST_BATTLE 4
#define ST_OVER 5
#define ST_END 6
#define ST_TRANS 7

#define B_INTRO 0
#define B_NEXT 1
#define B_CMD 2
#define B_LIST 3
#define B_TARGET 4
#define B_ANIM 5
#define B_WIN 6
#define B_LOSE 7
#define B_FLED 8

#define MN_TITLE 0
#define MN_INN 1
#define MN_ARMS 2
#define MN_ITEMS 3
#define MN_FIELD 4
#define MN_PICK 5

#define NE 22
#define NSK 15
#define NIT 5
#define NCH 12
#define NNPC 11
#define NSAVE 48

/* ---------------- records ---------------- */
struct mem {
    int hp;
    int mp;
    int lvl;
    int xp;
    int st;     /* 0 fine, 1 poisoned, 2 asleep */
    int wpn;
    int arm;
    int guard;
    int flash;
};
struct foe {
    int kind;
    int hp;
    int mhp;
    int st;
    int guard;
    int flash;
    int dead;   /* frames since it fell, 0 while standing */
    int big;    /* 1 normal, 2 or 3 for guardians */
};
struct popup {
    int x;
    int y;
    int n;      /* the number, or -1 for a word */
    int c;
    int t;
    const char *s;
};
/* BEGIN DIALOGUE (written by tools/carts/shardbound_strings.py) */
#define D_INTRO 0
#define D_ELDER0 1
#define D_ELDER1 2
#define D_ELDER2 3
#define D_ELDER3 4
#define D_WOMAN 5
#define D_KID 6
#define D_GUARD 7
#define D_BOY 8
#define D_HARBOR 9
#define D_FISHER 10
#define D_GIRL 11
#define D_SAGE 12
#define D_SCOUT 13
#define D_SAILOR 14
#define D_ROCKS 15
#define D_FIRE 16
#define D_SEALED 17
#define D_OPEN 18
#define D_BOSS0 19
#define D_BOSS1 20
#define D_BOSS2 21
#define D_BOSS3 22
#define D_SHARD0 23
#define D_SHARD1 24
#define D_SHARD2 25
#define D_END 26
const char *PAGES[] = {"p_intro1", "p_intro2", "p_intro3", "p_intro4", "p_elder01", "p_elder02", "p_elder03", "p_elder11", "p_elder12", "p_elder21", "p_elder22", "p_elder31", "p_elder32", "p_woman1", "p_kid1", "p_guard1", "p_boy1", "p_harbor1", "p_fisher1", "p_girl1", "p_sage1", "p_sage2", "p_scout1", "p_sailor1", "p_rocks1", "p_fire1", "p_sealed1", "p_open1", "p_boss01", "p_boss11", "p_boss21", "p_boss31", "p_boss32", "p_shard01", "p_shard02", "p_shard11", "p_shard21", "p_shard22", "p_end1", "p_end2", "p_end3", "p_end4"};
int DLG_FIRST[] = {0, 4, 7, 9, 11, 13, 14, 15, 16, 17, 18, 19, 20, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 35, 36, 38};
int DLG_COUNT[] = {4, 3, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 1, 2, 4};
const char *DLG_WHO[] = {"", "sp_elder", "sp_elder", "sp_elder", "sp_elder", "sp_woman", "sp_kid", "sp_guard", "sp_boy", "sp_harbor", "sp_fisher", "sp_girl", "sp_sage", "sp_scout", "sp_sailor", "", "", "", "", "", "sp_tide", "sp_wyrm", "sp_king", "", "", "", ""};
/* END DIALOGUE */

/* ---------------- the world ---------------- */
/* . grass  f forest  , road  s sand  = bridge  T tree  ^ mountain  ~ water
   R rocks (gone with one shard)  Q fire wall (gone with two)  1 2 towns  A B C dungeons  K the Spire */
const char *MAP0[] = {
    "^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
    "^^fffTTff..^^^^^~~^^^^^^^^^^^^^^^^^^^^^^",
    "^ffAff,ff...^^^~~~^^^^^^^^^^^^^^C^^^^^^^",
    "^fff,,,ff.....~~~..^^^^^^^^^^^^,,.^^^^^^",
    "^TTff,ff..f...~~....^^^^^^^^^^,,s.s.^^^^",
    "^T....,......~~......^^^^^^^^,,..ss..^^^",
    "^.....,......~~.......,,,,,Q,,.....s.^^^",
    "^.TT..,......~~........,^^^^^^,....ff.^^",
    "^..T..,......~~........,^^^^^^^K,..ff.^^",
    "^.....,,,,,,R==,,,,,,,,,^^^^^^^^^^^^^^^^",
    "^.....,......~~........,..............^^",
    "^.1,,,,......~~...ff...,..............^^",
    "^.....f......~~..ffff..,......ff......^^",
    "^TT..fff.....~~...ff...,.....ffff.....^^",
    "^TTT..f......~~........,......ff......^^",
    "^TT..........~~........,..............^^",
    "^T...........~~........,,,,,,,,,,.....^^",
    "^^...TT......~~...........ss.....,....^^",
    "^^^..TT.....~~~.......ss.ssss....,~~~~^^",
    "^^^^........~~~.....ssss2sss.....,~B~~^^",
    "^^^^^.....~~~~~~~~~sssss,ss......,~=~~^^",
    "^^^^^^~~~~~~~~~~~~~~~~~~~~ss.....,,,..^^",
    "^^^^^^^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~^^",
    "^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^"};
/* towns: H roof  h wall  I inn  W arms  P items  o well  * flowers  < the road out */
const char *MAP1[] = {
    "TTTTTTTTTTTTTTTTTTTT",
    "T,,,,,,,,,,,,,,,,,,T",
    "T,HHHH,,*,,,HHHH,*,T",
    "T,hhIh,,,,,,hWhh,,,T",
    "T,,,,,,,,o,,,,,,,,,T",
    "T*,,,,,,,,,,,,,,,,*T",
    "T,HHH,,,,,,,,,HHHH,T",
    "T,hPh,,*,,,,*,hhhh,T",
    "T,,,,,,,,,,,,,,,,,,T",
    "T,,*,,,,,,,,,,,*,,,T",
    "TTTTTTTTT<<TTTTTTTTT"};
const char *MAP2[] = {
    "~~~~~~~~~~~~~~~~~~~~",
    "~~~~~~~==~~~~~~~~~~~",
    "TT,,,,,,,,,,,,,,,,TT",
    "T,HHHH,,,,,,,HHHH,,T",
    "T,hIhh,,,o,,,hhWh,,T",
    "T,,,,,,,,,,,,,,,,,,T",
    "T*,HHHH,,,,,,,,,,,*T",
    "T,,hhPh,,,,,*,HHH,,T",
    "T,,,,,,,,,,,,,hhh,,T",
    "T,,*,,,,,,,,,,,,,*,T",
    "TTTTTTTTT<<TTTTTTTTT"};
/* dungeons: # wall  _ floor  $ chest  X the guardian  < the way out */
const char *MAP3[] = {
    "############################",
    "#<__#_______#______#___$####",
    "#_#_#_#####_#_####_#_#_#####",
    "#_#___#___#___#__#___#_____#",
    "#_#####_#_#####_##########_#",
    "#_____#_#_______#______#___#",
    "#####_#_#######_#_####_#_###",
    "#$______#_____#___#__#_#___#",
    "##_####_#_###_#####_##_###_#",
    "#______#___#_____#_______#_#",
    "#_######_#_#####_#_#####_#_#",
    "#________#_______#_#$______#",
    "#########################X##",
    "############################"};
const char *MAP4[] = {
    "############################",
    "#<_______#________#_______$#",
    "####_###_#_######_#_#####_##",
    "#____#___#_#____#___#___#__#",
    "#_####_###_#_##_#####_#_##_#",
    "#_#$___#___#__________#____#",
    "#_######_#####_#############",
    "#______#_____#___________#_#",
    "######_#####_###########_#_#",
    "#____#_____#___#_______#___#",
    "#_##_#####_###_#_#####_###_#",
    "#_#$_______#___#___#$#___#_#",
    "#_##########_#####_#_#####_#",
    "#________________________#X#",
    "############################"};
const char *MAP5[] = {
    "############################",
    "#____$#________#_________<_#",
    "#_###_#_######_#_#######_###",
    "#___#___#____#___#_____#___#",
    "###_#####_##_#####_###_###_#",
    "#___#_____#__#___#___#___#_#",
    "#_###_#####_##_#_###_###_#_#",
    "#_____#$__#____#___#___#___#",
    "#_#_###_###_#######_##_#####",
    "#_#___#_____#$____#__#_____#",
    "#_###_#######_###_##_#####_#",
    "#___#_________#___#________#",
    "###_###########_#####_######",
    "#X____________________#____#",
    "############################"};
const char *MAP6[] = {
    "############################",
    "#<___________#____________$#",
    "#_##########_#_##########_##",
    "#_#________#___#________#__#",
    "#_#_######_#####_######_##_#",
    "#_#_#$___#____________#____#",
    "#_#_#_##_#########_##_######",
    "#___#______________#_______#",
    "#####_###########_########_#",
    "#_____#_________#_______#__#",
    "#_#####_#######_#######_#_##",
    "#_______#_____#_______#_#__#",
    "#########_###_#########_##_#",
    "#____________#____________X#",
    "############################"};
int MAP_W[] = {40, 20, 20, 28, 28, 28, 28};
int MAP_H[] = {24, 11, 11, 14, 15, 15, 15};
int MAP_SX[] = {2, 9, 9, 1, 1, 25, 1};      /* where you arrive */
int MAP_SY[] = {12, 9, 9, 1, 1, 1, 1};
int MAP_RX[] = {0, 2, 24, 3, 35, 33, 32};    /* where you come out on the map */
int MAP_RY[] = {0, 12, 20, 3, 21, 3, 8};
int MAP_ZONE[] = {0, -1, -1, 3, 4, 5, 6};

/* ---------------- the people ---------------- */
/* map, x, y, sprite cell, dialogue */
int NPC[11][5] = {{1, 16, 8, 50, D_ELDER0}, {1, 6, 5, 51, D_WOMAN}, {1, 11, 8, 52, D_KID},   {1, 9, 1, 53, D_GUARD},
                  {2, 10, 2, 55, D_HARBOR}, {2, 4, 8, 51, D_FISHER}, {2, 16, 5, 52, D_GIRL}, {2, 12, 9, 50, D_SAGE},
                  {0, 22, 7, 53, D_SCOUT},  {2, 7, 1, 54, D_SAILOR}, {1, 3, 9, 52, D_BOY}};
int CH[12][5] = {{3, 23, 1, 1, 0},  {3, 1, 7, 0, 60},  {3, 20, 11, 1, 4},
                 {4, 26, 1, 0, 160}, {4, 3, 5, 1, 1},   {4, 3, 11, 1, 3},  {4, 20, 11, 1, 4},
                 {5, 5, 1, 1, 3},   {5, 7, 7, 0, 300}, {5, 13, 9, 1, 4},
                 {6, 26, 1, 1, 3},  {6, 5, 5, 1, 4}};  /* map, x, y, gold(0) or item(1), amount/item */

/* ---------------- the party ---------------- */
/* per class: max hp, max mp, attack, defence, magic, speed at level 1, and the growth per level in tenths */
int CL_BASE[3][6] = {{40, 6, 10, 6, 2, 7}, {26, 18, 5, 3, 11, 9}, {32, 14, 7, 5, 9, 8}};
int CL_GROW[3][6] = {{90, 10, 25, 16, 5, 8}, {50, 30, 10, 10, 26, 10}, {65, 25, 15, 13, 20, 9}};
const char *NAME_KEY[] = {"n0", "n1", "n2"};
/* weapons: attack, magic, price, per class and tier */
int WPN[3][4][3] = {{{3, 0, 0}, {8, 0, 60}, {15, 0, 240}, {24, 0, 640}},
                    {{1, 2, 0}, {2, 5, 50}, {4, 10, 220}, {6, 16, 600}},
                    {{2, 2, 0}, {5, 4, 50}, {9, 8, 220}, {14, 13, 600}}};
const char *WPN_KEY[] = {"w0", "w1", "w2", "w3", "w4", "w5", "w6", "w7", "w8", "w9", "w10", "w11"};
int ARM[4][2] = {{0, 0}, {4, 40}, {9, 170}, {15, 500}}; /* defence, price */
const char *ARM_KEY[] = {"a0", "a1", "a2", "a3"};
/* items: potion, ether, antidote, hi-potion, feather */
int IT_PRICE[] = {12, 40, 8, 45, 80};
const char *IT_KEY[] = {"i0", "i1", "i2", "i3", "i4"};
/* skills: class, level, mp, kind, element, power
   kinds: 0 hit one, 1 hit all, 2 spell one, 3 spell all, 4 heal one, 5 heal all, 6 cure, 7 revive, 8 sleep all
   elements: 0 none, 1 fire, 2 ice, 3 bolt, 4 holy */
int SK[15][6] = {{0, 1, 3, 0, 0, 18}, {0, 5, 6, 1, 0, 10}, {0, 10, 10, 0, 0, 30},
                 {1, 1, 3, 2, 1, 10}, {1, 1, 3, 2, 2, 10}, {1, 3, 4, 2, 3, 12}, {1, 4, 4, 8, 0, 60},
                 {1, 9, 9, 3, 1, 16}, {1, 11, 9, 3, 2, 18}, {1, 13, 10, 3, 3, 20},
                 {2, 1, 3, 4, 0, 12}, {2, 2, 2, 6, 0, 0}, {2, 6, 8, 5, 0, 10}, {2, 8, 10, 7, 0, 50},
                 {2, 10, 6, 2, 4, 26}};
const char *SK_KEY[] = {"k0", "k1", "k2", "k3", "k4", "k5", "k6", "k7", "k8", "k9", "k10", "k11", "k12", "k13", "k14"};

/* ---------------- monsters ---------------- */
/* hp, attack, defence, magic, speed, xp, gold, weak, resist, ability, rate %, second ability, ability element
   abilities: 1 poison bite, 2 sleep, 3 breath on all, 4 spell on one */
int EN[22][13] = {
    {14, 7, 2, 0, 4, 5, 5, 1, 0, 0, 0, 0, 0},        /* gloop */
    {11, 9, 1, 0, 9, 5, 4, 0, 0, 1, 25, 0, 0},       /* thorn rat */
    {10, 6, 1, 5, 11, 6, 6, 1, 0, 2, 30, 0, 0},      /* dust moth */
    {18, 11, 3, 0, 13, 9, 7, 3, 0, 0, 0, 0, 0},      /* cave bat */
    {26, 10, 5, 6, 3, 11, 9, 1, 0, 1, 40, 0, 0},     /* spore cap */
    {30, 13, 6, 0, 5, 13, 10, 1, 0, 0, 0, 0, 0},     /* mud crawler */
    {40, 17, 7, 0, 7, 18, 14, 2, 0, 1, 30, 0, 0},    /* marsh toad */
    {34, 12, 5, 14, 12, 20, 15, 2, 1, 4, 40, 0, 1},  /* sand wisp */
    {46, 20, 8, 0, 10, 22, 16, 1, 0, 0, 0, 0, 0},    /* reed stalker */
    {60, 22, 14, 0, 5, 28, 20, 3, 2, 0, 0, 0, 0},    /* coral crab */
    {70, 26, 12, 0, 8, 32, 24, 3, 0, 0, 0, 0, 0},    /* drowned knight */
    {50, 18, 9, 16, 14, 30, 22, 3, 0, 2, 35, 0, 0},  /* siren eel */
    {70, 26, 12, 24, 15, 48, 30, 2, 1, 4, 40, 0, 1}, /* ember imp */
    {120, 34, 22, 0, 4, 58, 34, 2, 1, 0, 0, 0, 0},   /* rock golem */
    {80, 30, 12, 0, 18, 52, 30, 2, 0, 1, 25, 0, 0},  /* ash hound */
    {150, 44, 24, 0, 14, 90, 50, 4, 0, 0, 0, 0, 0},  /* shade knight */
    {110, 30, 16, 36, 16, 84, 44, 4, 0, 2, 30, 4, 3},/* void eye */
    {120, 32, 18, 34, 15, 84, 44, 1, 2, 4, 45, 0, 2},/* frost wraith */
    {300, 19, 9, 10, 6, 120, 150, 1, 0, 1, 30, 3, 0},   /* Mossback */
    {700, 30, 14, 24, 12, 420, 400, 3, 2, 2, 25, 3, 2}, /* Tidecaller */
    {1400, 40, 20, 34, 14, 900, 800, 2, 1, 3, 35, 1, 1},/* Cinder Wyrm */
    {1700, 50, 26, 42, 18, 0, 0, 4, 0, 3, 30, 2, 0}};   /* the Hollow King */
const char *E_KEY[] = {"e0", "e1", "e2", "e3", "e4", "e5", "e6", "e7", "e8", "e9", "e10",
                       "e11", "e12", "e13", "e14", "e15", "e16", "e17", "e18", "e19", "e20", "e21"};
/* groups per zone: west fields, middle fields, highlands, cave, temple, peak, spire (-1 = nobody) */
int ZG[7][4][4] = {{{0, 0, -1, -1}, {1, 0, -1, -1}, {2, 1, -1, -1}, {0, 2, 1, -1}},
                   {{6, 7, -1, -1}, {8, 6, -1, -1}, {7, 7, 8, -1}, {6, 6, 7, -1}},
                   {{12, 14, -1, -1}, {13, 12, -1, -1}, {14, 14, 12, -1}, {13, 14, -1, -1}},
                   {{3, 4, -1, -1}, {5, 3, -1, -1}, {4, 4, 3, -1}, {3, 3, 5, -1}},
                   {{9, 11, -1, -1}, {10, 11, -1, -1}, {9, 10, 11, -1}, {11, 11, 10, -1}},
                   {{12, 13, 12, -1}, {14, 14, 13, -1}, {13, 12, 14, -1}, {12, 12, 14, 14}},
                   {{15, 16, -1, -1}, {17, 16, 15, -1}, {15, 17, -1, -1}, {16, 16, 17, -1}}};
/* battle backdrops per zone: sky, far, ground */
int BACK[7][3] = {{12, 27, 46}, {51, 11, 47}, {61, 37, 41}, {16, 21, 40}, {48, 19, 62}, {52, 53, 20}, {60, 18, 61}};

/* ---------------- state ---------------- */
struct mem party[3];
struct foe foes[4];
struct popup pops[10];
int nfoe = 0;
int inv[5];
int opened[12];
int boss_done[4];
int gold = 0;
int shards = 0;

int state = 0;
int tick = 0;
int timer = 0;
int played = 0;          /* seconds of play */
int frames = 0;
int shake = 0;
int map = 1;
int px = 9;
int py = 9;
int mv = 0;              /* pixels still to walk */
int dirx = 0;
int diry = 1;
int hx[3];               /* the last steps, for the two who follow */
int hy[3];
int danger = 20;
int steps = 0;
int toast_t = 0;
const char *toast_a = "";
const char *toast_b = "";
int place_t = 0;

/* dialogue */
int dlg = 0;
int dlg_page = 0;
int dlg_then = 0;        /* 0 back to walking, 1 guardian fight, 2 the end, 3 the title */

/* menus */
int mn_kind = 0;
int mn_n = 0;
int mn_cur = 0;
int mn_val[16];
int mn_num[16];
bool mn_dim[16];
const char *mn_lab[16];
const char *mn_side[16];
int pick_cur = 0;        /* who gets the potion in the party menu */
int pick_what = 0;
int has_save = 0;

/* battle */
int bstate = 0;
int zone = 0;
int boss = -1;           /* which guardian, or -1 */
int ord[10];
int ord_n = 0;
int ord_i = 0;
int actor = 0;
int cmd_cur = 0;
int list_kind = 0;       /* 1 skills, 2 items */
int choice = 0;          /* the chosen skill or item */
int tg_side = 0;         /* 0 monsters, 1 party */
int tg_cur = 0;
int gain_xp = 0;
int gain_gold = 0;
int lvup[3];
int eff_cell = -1;
int eff_t = 0;
int eff_x[4];
int eff_y[4];
int eff_n = 0;
const char *bn_a = "";
const char *bn_b = "";
int bn_t = 0;
int wins = 0;
int fights = 0;

/* ---------------- small helpers ---------------- */
int clampi(int v, int lo, int hi) {
    return v < lo ? lo : v > hi ? hi : v;
}

void beep(int kind) {
    if (kind == 0) sfx(880, 0.03, "square");
    if (kind == 1) sfx(1320, 0.06, "square");
    if (kind == 2) sfx(160, 0.12, "square");
    if (kind == 3) sfx(110, 0.12, "noise");
    if (kind == 4) sfx(660, 0.25, "triangle");
    if (kind == 5) sfx(440, 0.2, "saw");
}

void centered(const char *s, int y, int c) {
    int w = text(s, 0, -20, 0);
    text(s, 160 - w / 2, y, c);
}

void box(int x, int y, int w, int h) {
    rectfill(x, y, w, h, 49);
    rect(x, y, w, h, 51);
    rect(x + 1, y + 1, w - 2, h - 2, 17);
}

void toast(const char *a, const char *b) {
    toast_a = a;
    toast_b = b;
    toast_t = 120;
}

int stat(int m, int s) {
    int v = CL_BASE[m][s] + (party[m].lvl - 1) * CL_GROW[m][s] / 10;
    if (s == 2) v += WPN[m][party[m].wpn][0];
    if (s == 4) v += WPN[m][party[m].wpn][1];
    if (s == 3) v += ARM[party[m].arm][0];
    return v;
}

int need_xp(int l) {
    return 6 + l * l * 4 + l * 2;
}

void pop_add(int x, int y, int n, int c, const char *s) {
    for (int i = 0; i < 10; i++) {
        if (pops[i].t <= 0) {
            pops[i].x = x;
            pops[i].y = y;
            pops[i].n = n;
            pops[i].c = c;
            pops[i].t = 40;
            pops[i].s = s;
            return;
        }
    }
}

/* ---------------- the map ---------------- */
int raw(int m, int x, int y) {
    if (x < 0 || y < 0 || x >= MAP_W[m] || y >= MAP_H[m]) return '#';
    if (m == 0) return MAP0[y][x];
    if (m == 1) return MAP1[y][x];
    if (m == 2) return MAP2[y][x];
    if (m == 3) return MAP3[y][x];
    if (m == 4) return MAP4[y][x];
    if (m == 5) return MAP5[y][x];
    return MAP6[y][x];
}

int chest_at(int x, int y) {
    for (int i = 0; i < NCH; i++)
        if (CH[i][0] == map && CH[i][1] == x && CH[i][2] == y) return i;
    return -1;
}

int npc_at(int x, int y) {
    for (int i = 0; i < NNPC; i++)
        if (NPC[i][0] == map && NPC[i][1] == x && NPC[i][2] == y) return i;
    return -1;
}

/* the tile as it is now: the rocks and the fire wall fall, guardians leave */
int tile(int x, int y) {
    int t = raw(map, x, y);
    if (t == 'R' && shards >= 1) return ',';
    if (t == 'Q' && shards >= 2) return ',';
    if (t == 'X' && boss_done[map - 3] == 1) return '_';
    return t;
}

bool walkable(int t) {
    return t == '.' || t == ',' || t == 'f' || t == 's' || t == '=' || t == '_' || t == '*' || t == '<' || t == '1' ||
           t == '2' || t == 'A' || t == 'B' || t == 'C' || t == 'K';
}

int zone_here(void) {
    if (map > 0) return MAP_ZONE[map];
    if (px < 13) return 0;
    if (px >= 28 && py <= 8) return 2;
    return 1;
}

const char *song_here(void) {
    if (map == 1 || map == 2) return "town";
    if (map >= 3) return "dungeon";
    return "field";
}

void enter_map(int m, int x, int y) {
    map = m;
    px = x;
    py = y;
    mv = 0;
    for (int i = 0; i < 3; i++) {
        hx[i] = x;
        hy[i] = y;
    }
    danger = randint(12, 24);
    place_t = 120;
    music(song_here());
}

/* ---------------- saving (only at inns) ---------------- */
const char *SK_SAVE[] = {"s0", "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "s12", "s13", "s14", "s15",
                         "s16", "s17", "s18", "s19", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27", "s28", "s29", "s30", "s31",
                         "s32", "s33", "s34", "s35", "s36", "s37", "s38", "s39", "s40", "s41", "s42", "s43", "s44", "s45", "s46", "s47"};
int sv[48];

void save_game(void) {
    sv[0] = map;
    sv[1] = px;
    sv[2] = py;
    sv[3] = gold;
    sv[4] = shards;
    sv[5] = played;
    for (int i = 0; i < 4; i++) sv[6 + i] = boss_done[i];
    for (int i = 0; i < NCH; i++) sv[10 + i] = opened[i];
    for (int i = 0; i < NIT; i++) sv[22 + i] = inv[i];
    for (int m = 0; m < 3; m++) {
        int b = 27 + m * 7;
        sv[b] = party[m].hp;
        sv[b + 1] = party[m].mp;
        sv[b + 2] = party[m].lvl;
        sv[b + 3] = party[m].xp;
        sv[b + 4] = party[m].st;
        sv[b + 5] = party[m].wpn;
        sv[b + 6] = party[m].arm;
    }
    for (int i = 0; i < NSAVE; i++) save(SK_SAVE[i], sv[i]);
    save("ok", 1);
    has_save = 1;
}

void load_game(void) {
    for (int i = 0; i < NSAVE; i++) sv[i] = load(SK_SAVE[i], 0);
    gold = sv[3];
    shards = sv[4];
    played = sv[5];
    for (int i = 0; i < 4; i++) boss_done[i] = sv[6 + i];
    for (int i = 0; i < NCH; i++) opened[i] = sv[10 + i];
    for (int i = 0; i < NIT; i++) inv[i] = sv[22 + i];
    for (int m = 0; m < 3; m++) {
        int b = 27 + m * 7;
        party[m].hp = sv[b];
        party[m].mp = sv[b + 1];
        party[m].lvl = sv[b + 2];
        party[m].xp = sv[b + 3];
        party[m].st = sv[b + 4];
        party[m].wpn = sv[b + 5];
        party[m].arm = sv[b + 6];
        party[m].guard = 0;
        party[m].flash = 0;
    }
    enter_map(sv[0], sv[1], sv[2]);
    state = ST_WALK;
}

void new_game(void) {
    for (int m = 0; m < 3; m++) {
        party[m].lvl = 1;
        party[m].xp = 0;
        party[m].st = 0;
        party[m].wpn = 0;
        party[m].arm = 0;
        party[m].hp = stat(m, 0);
        party[m].mp = stat(m, 1);
        party[m].guard = 0;
        party[m].flash = 0;
    }
    for (int i = 0; i < NIT; i++) inv[i] = 0;
    inv[0] = 3;
    inv[2] = 1;
    for (int i = 0; i < NCH; i++) opened[i] = 0;
    for (int i = 0; i < 4; i++) boss_done[i] = 0;
    gold = 100;
    shards = 0;
    played = 0;
    frames = 0;
    enter_map(1, 9, 9);
}

/* ---------------- dialogue ---------------- */
void talk(int d, int then) {
    dlg = d;
    dlg_page = 0;
    dlg_then = then;
    state = ST_DLG;
    timer = 0;
    beep(0);
}

void start_battle(int z, int b);

void dialogue_done(void) {
    state = ST_WALK;
    if (dlg_then == 1) start_battle(MAP_ZONE[map], map - 3);
    if (dlg_then == 2) {
        state = ST_END;
        timer = 0;
        int w = load("wins", 0) + 1;
        save("wins", w);
        int best = load("best", 0);
        if (best == 0 || played < best) save("best", played);
        music("town");
    }
    if (dlg_then == 3) state = ST_TITLE;
}

void update_dialogue(void) {
    if (timer < 8) return;
    if (btnp(A) || btnp(B)) {
        dlg_page++;
        timer = 0;
        beep(0);
        if (dlg_page >= DLG_COUNT[dlg]) dialogue_done();
    }
}

/* ---------------- menus ---------------- */
void mn_clear(int kind) {
    mn_kind = kind;
    mn_n = 0;
    mn_cur = 0;
}

void mn_add(const char *label, int val, int num, bool dim, const char *side) {
    if (mn_n >= 16) return;
    mn_lab[mn_n] = label;
    mn_val[mn_n] = val;
    mn_num[mn_n] = num;
    mn_dim[mn_n] = dim;
    mn_side[mn_n] = side;
    mn_n++;
}

void open_title(void) {
    state = ST_TITLE;
    has_save = load("ok", 0);
    mn_clear(MN_TITLE);
    mn_add(tr("new"), 0, -1, false, "");
    mn_add(tr("continue"), 1, -1, has_save == 0, "");
    if (has_save == 1) mn_cur = 1;
    music("title");
}

int inn_price(void) {
    return map == 1 ? 20 : 40;
}

void open_inn(void) {
    mn_clear(MN_INN);
    mn_add(tr("rest"), 1, inn_price(), gold < inn_price(), "");
    mn_add(tr("leave"), 0, -1, false, "");
    state = ST_MENU;
}

void fill_arms(void) {
    int keep = mn_cur;
    mn_clear(MN_ARMS);
    int lo = map == 1 ? 1 : 2;
    int hi = map == 1 ? 1 : 3;
    for (int t = lo; t <= hi; t++) {
        for (int m = 0; m < 3; m++)
            mn_add(tr(WPN_KEY[m * 4 + t]), m * 10 + t, WPN[m][t][2], party[m].wpn >= t || gold < WPN[m][t][2], tr(NAME_KEY[m]));
        mn_add(tr(ARM_KEY[t]), 100 + t, ARM[t][1], gold < ARM[t][1], "");
    }
    mn_cur = clampi(keep, 0, mn_n - 1);
}

void fill_items(void) {
    int keep = mn_cur;
    mn_clear(MN_ITEMS);
    for (int i = 0; i < NIT; i++) {
        if (i == 3 && map == 1) continue;
        mn_add(tr(IT_KEY[i]), i, IT_PRICE[i], gold < IT_PRICE[i] || inv[i] >= 9, "");
    }
    mn_cur = clampi(keep, 0, mn_n - 1);
}

bool healer_can(int s) {
    return party[2].hp > 0 && party[2].st != 2 && party[2].lvl >= SK[s][1] && party[2].mp >= SK[s][2];
}

void fill_field(void) {
    int keep = mn_cur;
    mn_clear(MN_FIELD);
    for (int i = 0; i < NIT; i++)
        if (inv[i] > 0) mn_add(tr(IT_KEY[i]), 100 + i, inv[i], false, "");
    for (int s = 10; s <= 13; s++)
        if (party[2].lvl >= SK[s][1]) mn_add(tr(SK_KEY[s]), s, SK[s][2], !healer_can(s), "");
    mn_cur = clampi(keep, 0, mn_n - 1);
}

void open_field(void) {
    mn_cur = 0;
    fill_field();
    state = ST_MENU;
}

/* item i or healer skill s (as 10..13) used on member t outside or inside battle; false when it does nothing */
bool helps(int what, int t) {
    struct mem *p = &party[t];
    if (what == 0 || what == 3 || what == 10 || what == 12) return p->hp > 0 && p->hp < stat(t, 0);
    if (what == 1) return p->hp > 0 && p->mp < stat(t, 1);
    if (what == 2) return p->hp > 0 && p->st == 1;
    if (what == 11) return p->hp > 0 && p->st != 0;
    if (what == 4 || what == 13) return p->hp <= 0;
    return false;
}

int heal_amount(int what) {
    if (what == 0) return 50;
    if (what == 3) return 150;
    return SK[what][5] + stat(2, 4) * 3 / 2;
}

/* returns the amount healed (or 1 for a cure) */
int apply_help(int what, int t) {
    struct mem *p = &party[t];
    int mhp = stat(t, 0);
    int n = 0;
    if (what == 0 || what == 3 || what == 10 || what == 12) {
        n = heal_amount(what);
        if (p->hp + n > mhp) n = mhp - p->hp;
        p->hp += n;
    } else if (what == 1) {
        n = 25;
        if (p->mp + n > stat(t, 1)) n = stat(t, 1) - p->mp;
        p->mp += n;
    } else if (what == 2 || what == 11) {
        p->st = 0;
        n = 1;
    } else if (what == 4 || what == 13) {
        p->hp = what == 4 ? mhp * 3 / 10 : mhp / 2;
        p->st = 0;
        n = p->hp;
    }
    return n;
}

void field_use(int t) {
    int v = mn_val[mn_cur];
    int what = v >= 100 ? v - 100 : v;
    if (v == 12) {
        bool any = false;
        for (int m = 0; m < 3; m++)
            if (helps(12, m)) any = true;
        if (!any) {
            beep(2);
            return;
        }
        for (int m = 0; m < 3; m++)
            if (party[m].hp > 0) apply_help(12, m);
        party[2].mp -= SK[12][2];
        beep(4);
        fill_field();
        return;
    }
    if (!helps(what, t)) {
        beep(2);
        return;
    }
    apply_help(what, t);
    if (v >= 100) inv[what]--;
    else party[2].mp -= SK[v][2];
    party[t].flash = 12;
    beep(4);
    fill_field();
}

void buy(void) {
    int v = mn_val[mn_cur];
    if (mn_dim[mn_cur]) {
        beep(2);
        return;
    }
    gold -= mn_num[mn_cur];
    if (mn_kind == MN_ITEMS) {
        inv[v]++;
        fill_items();
    } else if (v >= 100) {
        for (int m = 0; m < 3; m++)
            if (party[m].arm < v - 100) party[m].arm = v - 100;
        fill_arms();
    } else {
        party[v / 10].wpn = v % 10;
        fill_arms();
    }
    sfx(1046, 0.12, "triangle");
}

void update_menu(void) {
    if (mn_kind == MN_PICK) {
        if (btnp(UP)) pick_cur = (pick_cur + 2) % 3;
        if (btnp(DOWN)) pick_cur = (pick_cur + 1) % 3;
        if (btnp(B)) {
            mn_kind = MN_FIELD;
            beep(0);
        }
        if (btnp(A)) {
            mn_kind = MN_FIELD;
            field_use(pick_cur);
        }
        return;
    }
    if (mn_n > 0 && btnp(UP)) {
        mn_cur = (mn_cur + mn_n - 1) % mn_n;
        beep(0);
    }
    if (mn_n > 0 && btnp(DOWN)) {
        mn_cur = (mn_cur + 1) % mn_n;
        beep(0);
    }
    if (btnp(B) || (btnp(START) && mn_kind == MN_FIELD)) {
        state = ST_WALK;
        beep(0);
        return;
    }
    if (!btnp(A) || mn_n == 0) return;
    if (mn_kind == MN_INN) {
        if (mn_val[mn_cur] == 0) {
            state = ST_WALK;
            return;
        }
        if (mn_dim[mn_cur]) {
            beep(2);
            return;
        }
        gold -= inn_price();
        for (int m = 0; m < 3; m++) {
            party[m].hp = stat(m, 0);
            party[m].mp = stat(m, 1);
            party[m].st = 0;
        }
        save_game();
        state = ST_WALK;
        toast(tr("rested"), "");
        sfx(523, 0.4, "triangle");
    } else if (mn_kind == MN_ARMS || mn_kind == MN_ITEMS) {
        buy();
    } else if (mn_kind == MN_FIELD) {
        int v = mn_val[mn_cur];
        if (mn_dim[mn_cur]) {
            beep(2);
            return;
        }
        if (v == 12) field_use(0);
        else {
            mn_kind = MN_PICK;
            pick_what = v;
            beep(1);
        }
    }
}

/* ---------------- walking ---------------- */
void step_done(void) {
    int t = tile(px, py);
    steps++;
    for (int m = 0; m < 3; m++)
        if (party[m].st == 1 && party[m].hp > 1 && steps % 4 == 0) party[m].hp--;
    if (t == '<') {
        enter_map(0, MAP_RX[map], MAP_RY[map]);
        return;
    }
    if (map == 0) {
        int dest = t == '1' ? 1 : t == '2' ? 2 : t == 'A' ? 3 : t == 'B' ? 4 : t == 'C' ? 5 : t == 'K' ? 6 : -1;
        if (dest == 6 && shards < 3) {
            px = hx[0];
            py = hy[0];
            talk(D_SEALED, 0);
            return;
        }
        if (dest > 0) {
            enter_map(dest, MAP_SX[dest], MAP_SY[dest]);
            if (dest == 6 && boss_done[3] == 0) talk(D_OPEN, 0);
            return;
        }
    }
    int w = t == 'f' ? 2 : (t == '.' || t == 's' || t == '_') ? 1 : 0;
    if (map == 1 || map == 2) w = 0;
    danger -= w;
    if (w > 0 && danger <= 0) start_battle(zone_here(), -1);
}

void bump(int x, int y) {
    int t = tile(x, y);
    int n = npc_at(x, y);
    if (n >= 0) {
        int d = NPC[n][4];
        if (n == 0) d = D_ELDER0 + (shards > 3 ? 3 : shards);
        talk(d, 0);
        return;
    }
    if (t == 'I') open_inn();
    if (t == 'W') {
        mn_cur = 0;
        fill_arms();
        state = ST_MENU;
    }
    if (t == 'P') {
        mn_cur = 0;
        fill_items();
        state = ST_MENU;
    }
    if (t == 'R') talk(D_ROCKS, 0);
    if (t == 'Q') talk(D_FIRE, 0);
    if (t == 'X') talk(D_BOSS0 + map - 3, 1);
    if (t == '$') {
        int c = chest_at(x, y);
        if (c >= 0 && opened[c] == 0) {
            opened[c] = 1;
            if (CH[c][3] == 0) {
                gold += CH[c][4];
                toast(tr("found_gold"), str(CH[c][4]));
            } else {
                inv[CH[c][4]]++;
                toast(tr("found"), tr(IT_KEY[CH[c][4]]));
            }
            sfx(988, 0.2, "triangle");
        }
    }
}

void update_walk(void) {
    if (mv > 0) {
        mv -= btn(B) || btn(C) ? 4 : 2;
        if (mv <= 0) {
            mv = 0;
            step_done();
        }
        return;
    }
    if (btnp(START)) {
        open_field();
        beep(1);
        return;
    }
    int dx = 0;
    int dy = 0;
    if (btn(LEFT)) dx = -1;
    else if (btn(RIGHT)) dx = 1;
    else if (btn(UP)) dy = -1;
    else if (btn(DOWN)) dy = 1;
    if (dx == 0 && dy == 0) return;
    dirx = dx;
    diry = dy;
    int nx = px + dx;
    int ny = py + dy;
    if (!walkable(tile(nx, ny)) || npc_at(nx, ny) >= 0) {
        if (btnp(LEFT) || btnp(RIGHT) || btnp(UP) || btnp(DOWN) || btnp(A)) bump(nx, ny);
        return;
    }
    for (int i = 2; i > 0; i--) {
        hx[i] = hx[i - 1];
        hy[i] = hy[i - 1];
    }
    hx[0] = px;
    hy[0] = py;
    px = nx;
    py = ny;
    mv = 16;
}

/* ---------------- battle ---------------- */
bool is_alive(int a) {
    if (a < 3) return party[a].hp > 0;
    return a - 3 < nfoe && foes[a - 3].hp > 0;
}

const char *who(int a) {
    if (a < 3) return tr(NAME_KEY[a]);
    return tr(E_KEY[foes[a - 3].kind]);
}

int speed_of(int a) {
    if (a < 3) return stat(a, 5);
    return EN[foes[a - 3].kind][4];
}

int foe_size(int i) {
    return 32 * foes[i].big;
}

int foe_x(int i) {
    if (foes[i].big > 1) return i == 0 ? 20 : 112;
    int X[] = {30, 96, 46, 112};
    return X[i];
}

int foe_y(int i) {
    if (foes[i].big == 3) return 14;
    if (foes[i].big == 2) return 34;
    int Y[] = {40, 28, 84, 74};
    return Y[i];
}

int mem_x(int m) {
    return 254 + m * 8 - (bstate >= B_CMD && bstate <= B_TARGET && actor == m ? 14 : 0);
}

int mem_y(int m) {
    return 26 + m * 32;
}

int act_cx(int a) {
    if (a < 3) return mem_x(a) + 16;
    return foe_x(a - 3) + foe_size(a - 3) / 2;
}

int act_cy(int a) {
    if (a < 3) return mem_y(a) + 16;
    return foe_y(a - 3) + foe_size(a - 3) / 2;
}

void start_battle(int z, int b) {
    zone = z;
    boss = b;
    nfoe = 0;
    int g = randint(0, 3);
    for (int i = 0; i < 4; i++) {
        int k = ZG[z][g][i];
        if (b >= 0) k = i == 0 ? 18 + b : (b == 1 && i < 3) ? 11 : -1;
        if (k < 0) break;
        foes[nfoe].kind = k;
        foes[nfoe].hp = EN[k][0];
        foes[nfoe].mhp = EN[k][0];
        foes[nfoe].st = 0;
        foes[nfoe].guard = 0;
        foes[nfoe].flash = 0;
        foes[nfoe].dead = 0;
        foes[nfoe].big = k >= 18 ? (k == 21 ? 3 : 2) : 1;
        nfoe++;
    }
    for (int m = 0; m < 3; m++) party[m].guard = 0;
    for (int i = 0; i < 10; i++) pops[i].t = 0;
    bstate = B_INTRO;
    state = ST_TRANS;
    timer = 0;
    eff_t = 0;
    bn_t = 0;
    fights++;
    music(b >= 0 ? "boss" : "battle");
    sfx(220, 0.3, "saw");
}

void new_round(void) {
    ord_n = 0;
    for (int a = 0; a < 3 + nfoe; a++) {
        if (!is_alive(a)) continue;
        ord[ord_n++] = a;
        /* the Hollow King acts twice once he is hurt */
        if (a >= 3 && foes[a - 3].kind == 21 && foes[a - 3].hp * 2 < foes[a - 3].mhp) ord[ord_n++] = a;
    }
    int key[10];
    for (int i = 0; i < ord_n; i++) key[i] = speed_of(ord[i]) * 4 + randint(0, 12);
    for (int i = 0; i < ord_n; i++)
        for (int j = i + 1; j < ord_n; j++)
            if (key[j] > key[i]) {
                int t = key[i];
                key[i] = key[j];
                key[j] = t;
                t = ord[i];
                ord[i] = ord[j];
                ord[j] = t;
            }
    ord_i = 0;
}

int party_alive(void) {
    int n = 0;
    for (int m = 0; m < 3; m++)
        if (party[m].hp > 0) n++;
    return n;
}

int foes_alive(void) {
    int n = 0;
    for (int i = 0; i < nfoe; i++)
        if (foes[i].hp > 0) n++;
    return n;
}

void banner(const char *a, const char *b) {
    bn_a = a;
    bn_b = b;
    bn_t = 50;
}

void effect(int cell, int a) {
    eff_cell = cell;
    eff_t = 24;
    if (eff_n < 4) {
        eff_x[eff_n] = act_cx(a);
        eff_y[eff_n] = act_cy(a);
        eff_n++;
    }
}

void damage(int a, int n, bool wake) {
    if (n < 1) n = 1;
    if (a < 3) {
        struct mem *p = &party[a];
        if (p->guard) n = (n + 1) / 2;
        p->hp -= n;
        p->flash = 14;
        if (wake && p->st == 2) p->st = 0;
        if (p->hp <= 0) {
            p->hp = 0;
            p->st = 0;
            pop_add(act_cx(a), act_cy(a) - 18, -1, 8, tr("ko"));
        }
        shake = n > stat(a, 0) / 4 ? 8 : 4;
    } else {
        struct foe *f = &foes[a - 3];
        if (f->guard) n = (n + 1) / 2;
        f->hp -= n;
        f->flash = 14;
        if (wake && f->st == 2) f->st = 0;
        if (f->hp <= 0) {
            f->hp = 0;
            f->st = 0;
            f->dead = 1;
            sfx(150, 0.3, "noise");
        }
        if (f->big > 1) shake = 3;
    }
    pop_add(act_cx(a), act_cy(a) - 8, n, 7, "");
}

int vary(int n) {
    return n * randint(88, 112) / 100;
}

/* weakness: 2 = twice, 0 = half, 1 = normal */
int elem_mult(int a, int el) {
    if (a < 3 || el == 0) return 1;
    int k = foes[a - 3].kind;
    if (EN[k][7] == el) return 2;
    if (EN[k][8] == el) return 0;
    return 1;
}

int defence(int a) {
    if (a < 3) return stat(a, 3);
    return EN[foes[a - 3].kind][2];
}

void hit(int a, int t, int pct) {
    int atk = a < 3 ? stat(a, 2) : EN[foes[a - 3].kind][1];
    int n = vary(atk * pct / 100 - defence(t) / 2);
    if (randint(0, 99) < 6) {
        n = n * 3 / 2;
        pop_add(act_cx(t), act_cy(t) - 22, -1, 10, tr("crit"));
    }
    damage(t, n, true);
    effect(82, t);
}

void spell(int a, int t, int power, int el) {
    int mag = a < 3 ? stat(a, 4) : EN[foes[a - 3].kind][3] * 13 / 10;
    int n = vary(power + mag - defence(t) / 4);
    int k = elem_mult(t, el);
    if (k == 2) {
        n = n * 2;
        pop_add(act_cx(t), act_cy(t) - 22, -1, 10, tr("weak"));
    }
    if (k == 0) n = n / 2;
    damage(t, n, false);
    effect(el == 0 ? 87 : 82 + el, t);
}

void put_to_sleep(int t, int pct) {
    bool boss_foe = t >= 3 && foes[t - 3].big > 1;
    if (boss_foe || randint(0, 99) >= pct) {
        pop_add(act_cx(t), act_cy(t) - 8, -1, 6, tr("miss"));
        return;
    }
    if (t < 3) party[t].st = 2;
    else foes[t - 3].st = 2;
    pop_add(act_cx(t), act_cy(t) - 8, -1, 12, tr("sleep"));
}

void party_skill(int a, int s, int t) {
    int kind = SK[s][3];
    party[a].mp -= SK[s][2];
    banner(who(a), tr(SK_KEY[s]));
    if (kind == 0) hit(a, t, 100 + SK[s][5] * 5);
    if (kind == 1)
        for (int i = 0; i < nfoe; i++)
            if (foes[i].hp > 0) hit(a, 3 + i, 70 + SK[s][5] * 3);
    if (kind == 2) spell(a, t, SK[s][5], SK[s][4]);
    if (kind == 3)
        for (int i = 0; i < nfoe; i++)
            if (foes[i].hp > 0) spell(a, 3 + i, SK[s][5], SK[s][4]);
    if (kind == 8)
        for (int i = 0; i < nfoe; i++)
            if (foes[i].hp > 0) put_to_sleep(3 + i, SK[s][5]);
    if (kind >= 4 && kind <= 7) {
        for (int m = 0; m < 3; m++) {
            if ((kind == 5 && party[m].hp > 0) || m == t) {
                int n = apply_help(s, m);
                party[m].flash = 10;
                pop_add(act_cx(m), act_cy(m) - 8, kind == 6 ? -1 : n, 11, tr("cured"));
                effect(86, m);
            }
        }
        sfx(784, 0.3, "triangle");
    } else {
        sfx(kind == 8 ? 330 : 520, 0.25, kind == 8 ? "triangle" : "saw");
    }
}

void party_item(int a, int it, int t) {
    inv[it]--;
    banner(who(a), tr(IT_KEY[it]));
    int n = apply_help(it, t);
    party[t].flash = 10;
    pop_add(act_cx(t), act_cy(t) - 8, it == 2 ? -1 : n, it == 1 ? 12 : 11, tr("cured"));
    effect(86, t);
    sfx(784, 0.3, "triangle");
}

int random_member(void) {
    int pick = randint(0, party_alive() - 1);
    for (int m = 0; m < 3; m++) {
        if (party[m].hp <= 0) continue;
        if (pick == 0) return m;
        pick--;
    }
    return 0;
}

void foe_ability(int a, int ab) {
    int k = foes[a - 3].kind;
    int el = EN[k][12];
    if (ab == 1) {
        int t = random_member();
        banner(who(a), tr("bite"));
        hit(a, t, 100);
        if (party[t].hp > 0 && randint(0, 99) < 55) {
            party[t].st = 1;
            pop_add(act_cx(t), act_cy(t) - 22, -1, 14, tr("poison"));
        }
        effect(87, t);
    }
    if (ab == 2) {
        int t = random_member();
        banner(who(a), tr("lull"));
        put_to_sleep(t, 70);
        effect(86, t);
        sfx(300, 0.4, "triangle");
    }
    if (ab == 3) {
        banner(who(a), tr(el == 1 ? "breath1" : el == 2 ? "breath2" : "breath0"));
        for (int m = 0; m < 3; m++)
            if (party[m].hp > 0) {
                int n = vary(EN[k][3] + 6 - stat(m, 3) / 4);
                damage(m, n, false);
                effect(el == 0 ? 87 : 82 + el, m);
            }
        sfx(90, 0.5, "noise");
    }
    if (ab == 4) {
        int t = random_member();
        banner(who(a), tr(SK_KEY[el == 1 ? 3 : el == 2 ? 4 : 5]));
        spell(a, t, 6, el);
        sfx(520, 0.25, "saw");
    }
}

void foe_turn(int a) {
    int k = foes[a - 3].kind;
    int r = randint(0, 99);
    if (EN[k][9] > 0 && r < EN[k][10]) foe_ability(a, EN[k][9]);
    else if (EN[k][11] > 0 && r < EN[k][10] + 25) foe_ability(a, EN[k][11]);
    else {
        int t = random_member();
        banner(who(a), tr("attack"));
        hit(a, t, 100);
        sfx(140, 0.12, "noise");
    }
}

void anim(int frames_) {
    bstate = B_ANIM;
    timer = 0;
    bn_t = frames_;
}

void finish_battle(void) {
    gain_xp = 0;
    gain_gold = 0;
    for (int i = 0; i < nfoe; i++) {
        gain_xp += EN[foes[i].kind][5];
        gain_gold += EN[foes[i].kind][6];
    }
    gold += gain_gold;
    for (int m = 0; m < 3; m++) {
        lvup[m] = 0;
        party[m].guard = 0;
        if (party[m].hp <= 0) continue;
        party[m].xp += gain_xp;
        while (party[m].xp >= need_xp(party[m].lvl) && party[m].lvl < 30) {
            int ohp = stat(m, 0);
            int omp = stat(m, 1);
            party[m].xp -= need_xp(party[m].lvl);
            party[m].lvl++;
            party[m].hp += stat(m, 0) - ohp;
            party[m].mp += stat(m, 1) - omp;
            lvup[m] = 1;
        }
    }
    bstate = B_WIN;
    timer = 0;
    wins++;
    music("-");
    sfx(784, 0.15, "square");
    sfx(1046, 0.4, "square");
}

void next_turn(void) {
    if (foes_alive() == 0) {
        finish_battle();
        return;
    }
    if (party_alive() == 0) {
        bstate = B_LOSE;
        timer = 0;
        music("-");
        sfx(110, 1.0, "saw");
        return;
    }
    while (true) {
        if (ord_i >= ord_n) new_round();
        actor = ord[ord_i];
        ord_i++;
        if (!is_alive(actor)) continue;
        break;
    }
    eff_n = 0;
    if (actor < 3) party[actor].guard = 0;
    else foes[actor - 3].guard = 0;
    int st = actor < 3 ? party[actor].st : foes[actor - 3].st;
    if (st == 2) {
        if (randint(0, 99) < 35) {
            if (actor < 3) party[actor].st = 0;
            else foes[actor - 3].st = 0;
            banner(who(actor), tr("woke"));
        } else {
            banner(who(actor), tr("asleep"));
        }
        anim(30);
        return;
    }
    if (actor < 3) {
        bstate = B_CMD;
        cmd_cur = 0;
        timer = 0;
        return;
    }
    foe_turn(actor);
    anim(40);
}

/* poison bites at the end of a turn */
void end_of_turn(void) {
    if (actor < 3) {
        if (party[actor].st == 1 && party[actor].hp > 0) {
            damage(actor, stat(actor, 0) / 12, false);
            pop_add(act_cx(actor), act_cy(actor) - 22, -1, 14, tr("poison"));
        }
    }
}

int first_target(int side) {
    if (side == 0) {
        for (int i = 0; i < nfoe; i++)
            if (foes[i].hp > 0) return i;
        return 0;
    }
    return actor;
}

void begin_target(int side) {
    tg_side = side;
    tg_cur = first_target(side);
    bstate = B_TARGET;
}

void fill_list(void) {
    mn_clear(list_kind == 1 ? 10 : 11);
    if (list_kind == 1) {
        for (int s = 0; s < NSK; s++)
            if (SK[s][0] == actor && party[actor].lvl >= SK[s][1]) mn_add(tr(SK_KEY[s]), s, SK[s][2], party[actor].mp < SK[s][2], "");
    } else {
        for (int i = 0; i < NIT; i++)
            if (inv[i] > 0) mn_add(tr(IT_KEY[i]), i, inv[i], false, "");
    }
}

void command(int c) {
    if (c == 0) {
        choice = -1;
        begin_target(0);
    }
    if (c == 1 || c == 2) {
        list_kind = c;
        fill_list();
        if (mn_n == 0) {
            beep(2);
            return;
        }
        bstate = B_LIST;
    }
    if (c == 3) {
        party[actor].guard = 1;
        banner(who(actor), tr("defend"));
        anim(24);
        sfx(330, 0.1, "square");
    }
    if (c == 4) {
        if (boss >= 0) {
            banner(tr("noescape"), "");
            anim(30);
            beep(2);
            return;
        }
        int ps = 0;
        int fs = 0;
        for (int m = 0; m < 3; m++)
            if (party[m].hp > 0) ps += stat(m, 5);
        for (int i = 0; i < nfoe; i++)
            if (foes[i].hp > 0) fs += EN[foes[i].kind][4];
        if (randint(0, 99) < 55 + (ps / party_alive() - fs / foes_alive()) * 3) {
            bstate = B_FLED;
            timer = 0;
            sfx(660, 0.2, "triangle");
            music(song_here());
        } else {
            banner(tr("noescape"), "");
            anim(30);
            beep(2);
        }
    }
}

void confirm_target(void) {
    int t = tg_side == 0 ? 3 + tg_cur : tg_cur;
    if (choice < 0) {
        banner(who(actor), tr("attack"));
        hit(actor, t, 100);
        sfx(140, 0.12, "noise");
    } else if (list_kind == 1) {
        party_skill(actor, choice, t);
    } else {
        party_item(actor, choice, t);
    }
    anim(40);
}

void choose_from_list(void) {
    if (mn_dim[mn_cur]) {
        beep(2);
        return;
    }
    choice = mn_val[mn_cur];
    beep(1);
    if (list_kind == 2) {
        begin_target(1);
        return;
    }
    int kind = SK[choice][3];
    if (kind == 1 || kind == 3 || kind == 5 || kind == 8) {
        party_skill(actor, choice, 0);
        anim(44);
        return;
    }
    begin_target(kind >= 4 ? 1 : 0);
}

void move_target(int d) {
    if (tg_side == 1) {
        tg_cur = (tg_cur + 3 + d) % 3;
        return;
    }
    for (int k = 0; k < 4; k++) {
        tg_cur = (tg_cur + nfoe + d) % nfoe;
        if (foes[tg_cur].hp > 0) return;
    }
}

void update_battle(void) {
    for (int i = 0; i < nfoe; i++) {
        if (foes[i].flash > 0) foes[i].flash--;
        if (foes[i].dead > 0) foes[i].dead++;
    }
    if (bstate == B_INTRO) {
        if (timer > 50 || (timer > 12 && btnp(A))) {
            new_round();
            next_turn();
        }
        return;
    }
    if (bstate == B_CMD) {
        if (btnp(UP)) {
            cmd_cur = (cmd_cur + 4) % 5;
            beep(0);
        }
        if (btnp(DOWN)) {
            cmd_cur = (cmd_cur + 1) % 5;
            beep(0);
        }
        if (btnp(A)) {
            beep(1);
            command(cmd_cur);
        }
        return;
    }
    if (bstate == B_LIST) {
        if (btnp(UP)) {
            mn_cur = (mn_cur + mn_n - 1) % mn_n;
            beep(0);
        }
        if (btnp(DOWN)) {
            mn_cur = (mn_cur + 1) % mn_n;
            beep(0);
        }
        if (btnp(B)) bstate = B_CMD;
        if (btnp(A)) choose_from_list();
        return;
    }
    if (bstate == B_TARGET) {
        if (btnp(UP) || btnp(LEFT)) {
            move_target(-1);
            beep(0);
        }
        if (btnp(DOWN) || btnp(RIGHT)) {
            move_target(1);
            beep(0);
        }
        if (btnp(B)) bstate = choice < 0 ? B_CMD : B_LIST;
        if (btnp(A)) {
            if (tg_side == 1 && list_kind == 2 && choice >= 0 && !helps(choice, tg_cur)) {
                beep(2);
                return;
            }
            if (tg_side == 1 && list_kind == 1 && choice >= 0 && !helps(choice, tg_cur)) {
                beep(2);
                return;
            }
            confirm_target();
        }
        return;
    }
    if (bstate == B_ANIM) {
        if (timer > bn_t || (timer > 14 && btnp(A))) {
            end_of_turn();
            next_turn();
        }
        return;
    }
    if (bstate == B_WIN) {
        if (timer > 20 && btnp(A)) {
            state = ST_WALK;
            music(song_here());
            if (boss >= 0) {
                boss_done[boss] = 1;
                if (boss < 3) {
                    shards++;
                    talk(D_SHARD0 + boss, 0);
                } else {
                    talk(D_END, 2);
                }
            }
            danger = randint(14, 26);
        }
        return;
    }
    if (bstate == B_FLED) {
        if (timer > 24) {
            state = ST_WALK;
            danger = randint(8, 16);
        }
        return;
    }
    if (bstate == B_LOSE) {
        if (timer > 60) {
            state = ST_OVER;
            timer = 0;
        }
    }
}

/* ---------------- the loop ---------------- */
void update(void) {
    tick++;
    timer++;
    if (shake > 0) shake--;
    if (toast_t > 0) toast_t--;
    if (place_t > 0) place_t--;
    if (bn_t > 0 && bstate != B_ANIM) bn_t--;
    if (eff_t > 0) eff_t--;
    for (int i = 0; i < 10; i++)
        if (pops[i].t > 0) {
            pops[i].t--;
            if (pops[i].t > 28) pops[i].y--;
        }
    for (int m = 0; m < 3; m++)
        if (party[m].flash > 0) party[m].flash--;
    if (state != ST_TITLE && state != ST_END && state != ST_OVER) {
        frames++;
        if (frames % 60 == 0) played++;
    }
    if (tick == 1) open_title();
    if (state == ST_TITLE) {
        randint(0, 9); /* the frames you wait here stir the dice */
        if (btnp(UP) || btnp(DOWN)) {
            mn_cur = 1 - mn_cur;
            beep(0);
        }
        if (btnp(A) || btnp(START)) {
            if (mn_cur == 1 && has_save == 1) {
                load_game();
                beep(1);
            } else if (mn_cur == 0) {
                new_game();
                talk(D_INTRO, 0);
            } else {
                beep(2);
            }
        }
        return;
    }
    if (state == ST_WALK) update_walk();
    else if (state == ST_DLG) update_dialogue();
    else if (state == ST_MENU) update_menu();
    else if (state == ST_TRANS) {
        if (timer > 24) {
            state = ST_BATTLE;
            timer = 0;
        }
    } else if (state == ST_BATTLE) update_battle();
    else if (state == ST_OVER) {
        if (timer > 40 && btnp(A)) {
            if (load("ok", 0) == 1) load_game();
            else open_title();
        }
    } else if (state == ST_END) {
        if (timer > 120 && btnp(A)) open_title();
    }
}

/* ---------------- drawing the world ---------------- */
int cam_x = 0;
int cam_y = 0;

int cell_for(int t, int x, int y) {
    if (t == '.') return 0;
    if (t == 'f') return 1;
    if (t == ',') return map == 0 ? 2 : 16;
    if (t == 'T') return 3;
    if (t == '^') return 4;
    if (t == '~') return (tick / 30 + x + y) % 2 == 0 ? 5 : 6;
    if (t == '=') return 7;
    if (t == 's') return 8;
    if (t == 'R') return 9;
    if (t == 'Q') return 10;
    if (t == '1' || t == '2') return 11;
    if (t == 'A') return 12;
    if (t == 'B') return 13;
    if (t == 'C') return 14;
    if (t == 'K') return 15;
    if (t == 'H') return 17;
    if (t == 'h') return 18;
    if (t == 'I') return 19;
    if (t == 'W') return 20;
    if (t == 'P') return 21;
    if (t == '*') return 22;
    if (t == 'o') return 23;
    if (t == '#') return 24 + (map - 3) * 2;
    if (t == '_' || t == 'X') return 25 + (map - 3) * 2;
    if (t == '$') return opened[chest_at(x, y)] == 1 ? 33 : 32;
    if (t == '<') return map >= 3 ? 34 : 16;
    return 0;
}

int hero_cell(int m, bool moving) {
    int f = moving && (tick / 6) % 2 == 1 ? 1 : 0;
    if (m == 1) return 46 + f;
    if (m == 2) return 48 + f;
    if (diry < 0) return 42 + f;
    if (dirx != 0) return 44 + f;
    return 40 + f;
}

void draw_world(void) {
    int t16 = 16 - mv;
    int wx = px * 16 - dirx * mv;
    int wy = py * 16 - diry * mv;
    cam_x = clampi(wx - 152, 0, MAP_W[map] * 16 - 320);
    cam_y = clampi(wy - 82, 0, MAP_H[map] * 16 - 176);
    if (MAP_W[map] * 16 < 320) cam_x = (MAP_W[map] * 16 - 320) / 2;
    int sx = shake > 0 ? randint(-2, 2) : 0;
    cls(0);
    int x0 = cam_x / 16;
    int y0 = cam_y / 16;
    for (int y = y0; y <= y0 + 11; y++)
        for (int x = x0; x <= x0 + 20; x++) {
            if (x < 0 || y < 0 || x >= MAP_W[map] || y >= MAP_H[map]) continue;
            int t = tile(x, y);
            int c = cell_for(t, x, y);
            int dx = x * 16 - cam_x + sx;
            int dy = y * 16 - cam_y;
            spr(c, dx, dy);
            if (t == 'X') spr(88 + (map - 3) * 2, dx - 8, dy - 16, false, 2, 2);
        }
    for (int i = 0; i < NNPC; i++) {
        if (NPC[i][0] != map) continue;
        int bob = (tick / 20 + i) % 2;
        spr(NPC[i][3], NPC[i][1] * 16 - cam_x, NPC[i][2] * 16 - cam_y - bob);
    }
    /* the two who follow walk where you were */
    for (int k = 2; k >= 1; k--) {
        int fx = hx[k] * 16 + (hx[k - 1] - hx[k]) * t16;
        int fy = hy[k] * 16 + (hy[k - 1] - hy[k]) * t16;
        if (party[k].hp > 0) spr(hero_cell(k, mv > 0), fx - cam_x, fy - cam_y - 2);
    }
    spr(hero_cell(0, mv > 0), wx - cam_x, wy - cam_y - 2, dirx < 0);
}

void draw_bar(int x, int y, int w, int v, int mx, int c) {
    rectfill(x, y, w, 3, 17);
    if (mx > 0 && v > 0) rectfill(x, y, w * v / mx, 3, c);
}

void draw_party_panel(int x, int y, int sel) {
    box(x, y, 198, 50);
    for (int m = 0; m < 3; m++) {
        int yy = y + 4 + m * 15;
        int c = party[m].hp <= 0 ? 8 : party[m].flash > 0 && (tick / 2) % 2 == 0 ? 10 : 7;
        if (sel == m) rectfill(x + 3, yy - 1, 192, 14, 1);
        text(tr(NAME_KEY[m]), x + 6, yy, c);
        int hx_ = x + 58;
        int w = text(str(party[m].hp), hx_, yy, party[m].hp * 4 < stat(m, 0) ? 8 : 7);
        text("/", hx_ + w, yy, 5);
        text(str(stat(m, 0)), hx_ + w + 8, yy, 13);
        draw_bar(hx_, yy + 9, 56, party[m].hp, stat(m, 0), 11);
        text(str(party[m].mp), x + 122, yy, 12);
        draw_bar(x + 122, yy + 9, 24, party[m].mp, stat(m, 1), 12);
        w = text(tr("lv"), x + 152, yy, 5);
        text(str(party[m].lvl), x + 154 + w, yy, 13);
        if (party[m].st == 1) circfill(x + 190, yy + 4, 3, 61);
        if (party[m].st == 2) text("z", x + 187, yy, 12);
    }
}

void draw_menu_list(int x, int y, int w, int rows) {
    box(x, y, w, rows * 11 + 8);
    int first = mn_cur >= rows ? mn_cur - rows + 1 : 0;
    for (int i = first; i < mn_n && i < first + rows; i++) {
        int yy = y + 5 + (i - first) * 11;
        int c = mn_dim[i] ? 36 : 7;
        if (i == mn_cur) {
            rectfill(x + 3, yy - 1, w - 6, 10, 1);
            spr(36, x + 1, yy - 4);
        }
        text(mn_lab[i], x + 14, yy, c);
        if (mn_side[i][0] != 0) text(mn_side[i], x + w - 96, yy, 13);
        if (mn_num[i] >= 0) {
            const char *s = str(mn_num[i]);
            int nw = text(s, 0, -20, 0);
            text(s, x + w - 8 - nw, yy, mn_dim[i] ? 36 : 10);
        }
    }
}

void draw_gold(int x, int y) {
    box(x, y, 84, 16);
    int w = text(str(gold), x + 6, y + 4, 10);
    text(tr("g"), x + 8 + w, y + 4, 9);
}

void draw_menu(void) {
    if (mn_kind == MN_INN) {
        box(60, 24, 200, 16);
        text(tr("inn"), 68, 28, 10);
        draw_menu_list(60, 40, 200, 2);
        draw_gold(176, 70);
    }
    if (mn_kind == MN_ARMS || mn_kind == MN_ITEMS) {
        draw_menu_list(10, 8, 300, mn_n > 9 ? 9 : mn_n);
        draw_gold(226, 122);
        box(10, 122, 212, 40);
        if (mn_kind == MN_ARMS) {
            text(tr("arms_tip"), 16, 130, 6);
            text(tr("arms_tip2"), 16, 144, 6);
        } else {
            for (int i = 0; i < NIT; i++) {
                int x = 16 + (i / 3) * 104;
                int y = 127 + (i % 3) * 11;
                text(tr(IT_KEY[i]), x, y, 13);
                text(str(inv[i]), x + 84, y, 7);
            }
        }
    }
    if (mn_kind == MN_FIELD || mn_kind == MN_PICK) {
        draw_party_panel(6, 4, mn_kind == MN_PICK ? pick_cur : -1);
        draw_gold(210, 4);
        box(210, 22, 104, 32);
        for (int i = 0; i < 3; i++) {
            if (i < shards) spr(35, 216 + i * 18, 23);
            else rect(219 + i * 18, 26, 10, 10, 5);
        }
        int w = text(str(played / 60), 216, 42, 7);
        text(tr("min"), 220 + w, 42, 13);
        draw_menu_list(6, 58, 150, mn_n > 8 ? 8 : (mn_n < 1 ? 1 : mn_n));
        if (mn_n == 0) text("-", 24, 63, 5);
        box(160, 58, 154, 52);
        text(tr("atk"), 220, 63, 13);
        text(tr("def"), 252, 63, 13);
        text(tr("mag"), 284, 63, 13);
        for (int m = 0; m < 3; m++) {
            int yy = 75 + m * 11;
            text(tr(NAME_KEY[m]), 166, yy, 7);
            text(str(stat(m, 2)), 220, yy, 7);
            text(str(stat(m, 3)), 252, yy, 7);
            text(str(stat(m, 4)), 284, yy, 7);
        }
    }
}

void draw_dialogue(void) {
    box(8, 120, 304, 56);
    const char *whom = DLG_WHO[dlg];
    if (whom[0] != 0) {
        int w = text(tr(whom), 0, -20, 0);
        box(12, 108, w + 12, 14);
        text(tr(whom), 18, 111, 10);
    }
    text(tr(PAGES[DLG_FIRST[dlg] + dlg_page]), 16, 128, 7);
    if ((tick / 16) % 2 == 0) spr(36, 296, 160);
}

/* ---------------- drawing a battle ---------------- */
void draw_backdrop(void) {
    int sky = BACK[zone][0];
    int far = BACK[zone][1];
    int ground = BACK[zone][2];
    rectfill(0, 0, 320, 70, sky);
    for (int x = 0; x < 320; x += 4) {
        int h = 14 + (x * 7 + zone * 31) % 23 / 2 + (x / 40 % 2) * 6;
        rectfill(x, 70 - h, 4, h, far);
    }
    rectfill(0, 70, 320, 60, ground);
    for (int i = 0; i < 24; i++) pset((i * 53 + zone * 11) % 320, 74 + (i * 29) % 54, sky);
    if (zone == 2 || zone == 5) for (int i = 0; i < 12; i++) pset((i * 71 + tick) % 320, 60 - (i * 13 + tick / 2) % 60, 9);
}

void draw_battle(void) {
    int sx = shake > 0 ? randint(-shake, shake) / 2 : 0;
    int sy = shake > 0 ? randint(-shake, shake) / 2 : 0;
    draw_backdrop();
    for (int i = 0; i < nfoe; i++) {
        struct foe *f = &foes[i];
        if (f->hp <= 0 && (f->dead == 0 || f->dead > 24)) continue;
        if (f->dead > 0 && (f->dead / 3) % 2 == 0) continue;
        if (f->flash > 0 && (f->flash / 2) % 2 == 0) continue;
        int k = f->kind;
        int x = foe_x(i) + sx;
        int y = foe_y(i) + sy + ((tick / 20 + i) % 2);
        rectfill(x + 4, foe_y(i) + foe_size(i) - 2, foe_size(i) - 8, 3, 17);
        if (f->big == 1) {
            int cell = 64 + k;
            if (k >= 16) cell = 80 + k - 16;
            sspr((cell % 8) * 16, (cell / 8) * 16, 16, 16, x, y, 32, 32);
        } else {
            int cell = 88 + (k - 18) * 2;
            sspr((cell % 8) * 16, (cell / 8) * 16, 32, 32, x, y, 32 * f->big, 32 * f->big);
        }
        if (f->st == 2) text("z", x + foe_size(i) - 6, y - 4 - (tick / 10) % 4, 12);
        if (bstate == B_TARGET && tg_side == 0 && tg_cur == i && (tick / 8) % 2 == 0) spr(36, x - 12, y + foe_size(i) / 2 - 8);
    }
    for (int m = 0; m < 3; m++) {
        int x = mem_x(m) + sx;
        int y = mem_y(m) + sy;
        int cell = 56 + m * 2;
        if (party[m].hp <= 0) cell = 62;
        else if (bstate == B_ANIM && actor == m && timer < 16) cell++;
        if (party[m].flash > 0 && (party[m].flash / 2) % 2 == 0) continue;
        sspr((cell % 8) * 16, (cell / 8) * 16, 16, 16, x, y, 32, 32);
        if (party[m].st == 2) text("z", x + 26, y - 2 - (tick / 10) % 4, 12);
        if (party[m].st == 1) spr(87, x - 6, y);
        if (party[m].guard) rect(x - 2, y - 2, 36, 36, 12);
        if (bstate == B_TARGET && tg_side == 1 && tg_cur == m && (tick / 8) % 2 == 0) spr(36, x - 14, y + 8);
    }
    if (eff_t > 0 && eff_cell >= 0)
        for (int i = 0; i < eff_n; i++) {
            int s = 32 + (24 - eff_t);
            sspr((eff_cell % 8) * 16, (eff_cell / 8) * 16, 16, 16, eff_x[i] - s / 2, eff_y[i] - s / 2, s, s);
        }
    for (int i = 0; i < 10; i++) {
        if (pops[i].t <= 0) continue;
        if (pops[i].n >= 0) {
            const char *s = str(pops[i].n);
            int w = text(s, 0, -20, 0);
            text(s, pops[i].x - w / 2 + 1, pops[i].y + 1, 0);
            text(s, pops[i].x - w / 2, pops[i].y, pops[i].c == 7 ? 10 : pops[i].c);
        } else {
            int w = text(pops[i].s, 0, -20, 0);
            text(pops[i].s, pops[i].x - w / 2 + 1, pops[i].y + 1, 0);
            text(pops[i].s, pops[i].x - w / 2, pops[i].y, pops[i].c);
        }
    }
    if (bn_t > 0 && bn_a[0] != 0) {
        int w = text(bn_a, 0, -20, 0) + 8 + text(bn_b, 0, -20, 0);
        box(156 - w / 2, 2, w + 10, 15);
        int x = 161 - w / 2 + text(bn_a, 161 - w / 2, 6, 10);
        text(bn_b, x + 8, 6, 7);
    }
    /* the panel */
    draw_party_panel(118, 128, bstate == B_CMD || bstate == B_LIST ? actor : -1);
    if (bstate == B_CMD) {
        box(2, 128, 112, 50);
        const char *CMD[] = {"c0", "c1", "c2", "c3", "c4"};
        int first = cmd_cur > 3 ? cmd_cur - 3 : 0;
        for (int i = first; i < 5 && i < first + 4; i++) {
            int yy = 132 + (i - first) * 11;
            if (i == cmd_cur) {
                rectfill(5, yy - 1, 106, 10, 1);
                spr(36, 3, yy - 4);
            }
            text(tr(CMD[i]), 16, yy, 7);
        }
    } else if (bstate == B_LIST) {
        draw_menu_list(2, 76, 150, 4);
    } else if (bstate == B_INTRO) {
        box(2, 128, 112, 50);
        text(tr(boss >= 0 ? "guardian" : "appear"), 8, 134, 7);
        text(tr(boss >= 0 ? "guardian2" : "appear2"), 8, 146, 7);
    } else {
        box(2, 128, 112, 50);
        for (int i = 0; i < nfoe && i < 4; i++) {
            if (foes[i].hp <= 0) continue;
            text(tr(E_KEY[foes[i].kind]), 8, 133 + i * 11, i == tg_cur && bstate == B_TARGET && tg_side == 0 ? 10 : 7);
        }
    }
    if (bstate == B_WIN) {
        box(60, 30, 200, 86);
        centered(tr("victory"), 38, 10);
        int x = 80 + text(tr("xp"), 80, 54, 13);
        text(str(gain_xp), x + 8, 54, 7);
        x = 180 + text(tr("g"), 180, 54, 13);
        text(str(gain_gold), x + 8, 54, 10);
        int y = 70;
        for (int m = 0; m < 3; m++)
            if (lvup[m]) {
                int w = text(tr(NAME_KEY[m]), 80, y, 11);
                w += text(tr("lvup"), 88 + w, y, 11);
                text(str(party[m].lvl), 96 + w, y, 10);
                y += 11;
            }
        if (timer > 20 && (tick / 16) % 2 == 0) spr(36, 240, 98);
    }
    if (bstate == B_FLED) centered(tr("fled"), 60, 7);
    if (bstate == B_LOSE) {
        rectfill(0, 50, 320, 24, 0);
        centered(tr("fallen"), 58, 8);
    }
}

/* ---------------- screens ---------------- */
void draw_title(void) {
    cls(48);
    for (int i = 0; i < 60; i++) pset((i * 83) % 320, (i * 47 + tick / (1 + i % 3)) % 180, i % 5 == 0 ? 51 : 50);
    for (int y = 110; y < 180; y += 2) rectfill(0, y, 320, 2, y < 140 ? 49 : 17);
    int bob = (tick / 12) % 4 < 2 ? 0 : 1;
    sspr(0, 13 * 16, 32, 32, 128, 22 + bob, 64, 64);
    centered(tr("title"), 92, 10);
    centered(tr("tagline"), 104, 13);
    for (int i = 0; i < 2; i++) {
        int y = 124 + i * 14;
        if (i == mn_cur) spr(36, 112, y - 4);
        text(mn_lab[i], 130, y, mn_dim[i] ? 5 : 7);
    }
    int w = load("wins", 0);
    if (w > 0) {
        int x = 60 + text(tr("cleared"), 60, 160, 13);
        text(str(w), x + 6, 160, 10);
        int b = load("best", 0);
        x = 170 + text(tr("best"), 170, 160, 13);
        x += text(str(b / 60), x + 6, 160, 10);
        text(tr("min"), x + 10, 160, 13);
    }
    text(tr("keys"), 8, 171, 5);
}

void draw_hud(void) {
    if (place_t > 0) {
        const char *M[] = {"m0", "m1", "m2", "m3", "m4", "m5", "m6"};
        int w = text(tr(M[map]), 0, -20, 0);
        box(156 - w / 2, 6, w + 10, 16);
        text(tr(M[map]), 161 - w / 2, 10, 10);
    }
    if (toast_t > 0) {
        int w = text(toast_a, 0, -20, 0) + 8 + text(toast_b, 0, -20, 0);
        box(156 - w / 2, 150, w + 10, 16);
        int x = 161 - w / 2 + text(toast_a, 161 - w / 2, 154, 7);
        text(toast_b, x + 8, 154, 10);
    }
}

void draw(void) {
    if (state == ST_TITLE) {
        draw_title();
        return;
    }
    if (state == ST_BATTLE) {
        draw_battle();
        return;
    }
    if (state == ST_END) {
        cls(48);
        for (int i = 0; i < 80; i++) pset((i * 83) % 320, (i * 47 + tick / (1 + i % 3)) % 180, i % 4 == 0 ? 10 : 51);
        sspr(0, 13 * 16, 32, 32, 128, 20, 64, 64);
        centered(tr("end1"), 96, 10);
        centered(tr("end2"), 110, 7);
        int x = 110 + text(tr("time"), 110, 126, 13);
        x += text(str(played / 60), x + 6, 126, 10);
        text(tr("min"), x + 10, 126, 13);
        if (timer > 120) centered(tr("press"), 150, 13);
        return;
    }
    if (state == ST_OVER) {
        cls(0);
        centered(tr("over"), 70, 8);
        centered(tr(load("ok", 0) == 1 ? "over2" : "over3"), 90, 7);
        return;
    }
    draw_world();
    if (state == ST_TRANS) {
        for (int i = 0; i < 12; i++) {
            int w = timer * 14 - i * 6;
            if (w > 0) rectfill(i % 2 == 0 ? 0 : 320 - w, i * 15, w, 15, 0);
        }
        return;
    }
    draw_hud();
    if (state == ST_DLG) draw_dialogue();
    if (state == ST_MENU) draw_menu();
}
