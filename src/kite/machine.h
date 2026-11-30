#ifndef KITE_MACHINE_H
#define KITE_MACHINE_H
#include "kite/vm.h"
#include "render/texture.h"
#include "audio/mixer.h"
/* The KITE-16 computer: a VM plus its screen (240x135, palette colours), sprite sheet, buttons,
   sound, console and the frame loop that drives cartridges. */
#define KITE_W 240
#define KITE_H 135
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
    unsigned palette[32];
    unsigned char btn[8], btn_prev[8];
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
void kite_machine_reset(kite_machine *m);                       /* fresh VM, clear screen */
int  kite_machine_set_sprites(kite_machine *m, const void *png, size_t len); /* 0 ok */
int  kite_machine_set_json(kite_machine *m, const char *global, const char *json, size_t len);
/* Compile & start code. `kit` code runs to completion right away (it only defines things). */
int  kite_machine_load(kite_machine *m, kite_lang lang, const char *src, int kit);
void kite_machine_frame(kite_machine *m);
unsigned kite_palette(const kite_machine *m, int index);
void kite_print(kite_machine *m, const char *text);
#endif
