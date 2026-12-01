#ifndef KITE_MACHINE_H
#define KITE_MACHINE_H
#include "kite/vm.h"
#include "render/texture.h"
#include "audio/mixer.h"
#include "kite/ray3.h"
#include "kite/vec3.h"
/* The KITE computer: a VM plus its screen, palette, sprite sheet, buttons, mouse, sound, console
   and the frame loop that drives cartridges. It runs as a KITE-16 (240x135, 32 colours) or, for
   big games, as a KITE-32 (320x180, 64 colours, 5x the speed, raycaster and vector chips). */
#define KITE_W 240
#define KITE_H 135
#define KITE32_W 320
#define KITE32_H 180
#define KITE32_BUDGET 2000000
#define KITE_BUTTONS 9
#define KITE_VRAM 0x8000
#define KITE_CON_LINES 64
#define KITE_BUDGET 400000

typedef enum { KM_STOPPED, KM_MAIN, KM_CALLBACKS, KM_ERROR } kite_mode;
typedef enum { KL_PYTHON, KL_ASM, KL_C, KL_SCHEME, KL_HASKELL } kite_lang;

typedef struct kite_machine {
    kvm vm;
    bs_texture *screen, *sprites;
    const bs_texture *font;
    bs_mixer *mixer;
    int model, w, h;                   /* 16 or 32, and the screen size */
    unsigned palette[64];
    unsigned char btn[KITE_BUTTONS], btn_prev[KITE_BUTTONS];
    int mouse_x, mouse_y;
    unsigned char mouse[2], mouse_prev[2];
    int save_dirty;                    /* the cart called save() since the host last looked */
    kite_r3 r3;
    kite_v3 v3;
    kite_mode mode;
    int main_proto;
    char error[256];
    int error_line;
    char error_in[16];                 /* "kit" or "cart" */
    char console[KITE_CON_LINES][61];
    int ncon;
    long frame, budget;
    char music[32];            /* song the cart asked for ("" = none, "-" = stop) */
    int music_dirty;
    const char *c_header;      /* text of kite.h for KITE C, or the Haskell prelude (owned by the caller) */
} kite_machine;

void kite_machine_init(kite_machine *m, const bs_texture *font, bs_mixer *mixer);
void kite_machine_free(kite_machine *m);
void kite_machine_reset(kite_machine *m);                       /* fresh KITE-16 VM, clear screen */
void kite_machine_set_model(kite_machine *m, int model);        /* 16 or 32, right after reset */
int  kite_machine_set_sprites(kite_machine *m, const void *png, size_t len); /* 0 ok */
int  kite_machine_set_json(kite_machine *m, const char *global, const char *json, size_t len);
/* Compile & start code. `kit` code runs to completion right away (it only defines things). */
int  kite_machine_load(kite_machine *m, kite_lang lang, const char *src, int kit);
void kite_machine_frame(kite_machine *m);
unsigned kite_palette(const kite_machine *m, int index);
void kite_print(kite_machine *m, const char *text);
#endif
