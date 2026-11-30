#include "core/input.h"
#include <string.h>

#define DEADZONE 0.2f

void bs_input_init(bs_input *in) { memset(in, 0, sizeof *in); }

static int ok(int i, int n) { return i >= 0 && i < n; }

void bs_input_key(bs_input *in, int sc, int down) {
    if (!ok(sc, BS_KEYS)) return;
    in->key[sc] = (unsigned char)(down != 0);
    in->last_device = BS_DEV_KEYBOARD;
}

void bs_input_mouse_button(bs_input *in, int b, int down) {
    if (!ok(b, BS_MOUSE_BUTTONS)) return;
    in->mouse[b] = (unsigned char)(down != 0);
    in->last_device = BS_DEV_MOUSE;
}

void bs_input_mouse_motion(bs_input *in, float x, float y, float dx, float dy) {
    in->mouse_x = x;
    in->mouse_y = y;
    in->mouse_dx += dx;
    in->mouse_dy += dy;
    if (dx != 0 || dy != 0) in->last_device = BS_DEV_MOUSE;
}

void bs_input_wheel(bs_input *in, float dy) { in->wheel += dy; }

void bs_input_pad_button(bs_input *in, int b, int down) {
    if (!ok(b, BS_PAD_BUTTONS)) return;
    in->pad[b] = (unsigned char)(down != 0);
    in->last_device = BS_DEV_GAMEPAD;
}

void bs_input_pad_axis(bs_input *in, int a, float v) {
    if (!ok(a, BS_PAD_AXES)) return;
    if (v > -DEADZONE && v < DEADZONE) v = 0;
    else in->last_device = BS_DEV_GAMEPAD;
    in->axis[a] = v;
}

void bs_input_touch(bs_input *in, int id, float x, float y, int down) {
    int slot = -1, free_slot = -1;
    for (int i = 0; i < BS_TOUCHES; i++) {
        if (in->touch[i].active && in->touch[i].id == id) slot = i;
        /* a slot whose finger lifted this step keeps its 'ended' event until the step ends */
        if (!in->touch[i].active && !in->touch_ended[i] && free_slot < 0) free_slot = i;
    }
    in->last_device = BS_DEV_TOUCH;
    if (slot < 0) {
        if (!down || free_slot < 0) return;
        slot = free_slot;
        in->touch[slot] = (bs_touch){id, 1, x, y, x, y};
        in->touch_began[slot] = 1;
        return;
    }
    in->touch[slot].x = x;
    in->touch[slot].y = y;
    if (!down) {
        in->touch[slot].active = 0;
        in->touch_ended[slot] = 1;
    }
}

void bs_input_text(bs_input *in, const char *s) {
    size_t n = strlen(s);
    if (in->text_len + n >= sizeof in->text) return; /* shortcut: drops text beyond 63 bytes/step, fine for typing */
    memcpy(in->text + in->text_len, s, n + 1);
    in->text_len += (int)n;
}

void bs_input_end_step(bs_input *in) {
    memcpy(in->key_prev, in->key, sizeof in->key);
    memcpy(in->mouse_prev, in->mouse, sizeof in->mouse);
    memcpy(in->pad_prev, in->pad, sizeof in->pad);
    memset(in->touch_began, 0, sizeof in->touch_began);
    memset(in->touch_ended, 0, sizeof in->touch_ended);
    in->mouse_dx = in->mouse_dy = in->wheel = 0;
    in->text_len = 0;
    in->text[0] = 0;
}

int bs_input_key_down(const bs_input *in, int sc) { return ok(sc, BS_KEYS) && in->key[sc]; }
int bs_input_key_pressed(const bs_input *in, int sc) { return ok(sc, BS_KEYS) && in->key[sc] && !in->key_prev[sc]; }
int bs_input_key_released(const bs_input *in, int sc) { return ok(sc, BS_KEYS) && !in->key[sc] && in->key_prev[sc]; }
int bs_input_mouse_down(const bs_input *in, int b) { return ok(b, BS_MOUSE_BUTTONS) && in->mouse[b]; }
int bs_input_mouse_pressed(const bs_input *in, int b) { return ok(b, BS_MOUSE_BUTTONS) && in->mouse[b] && !in->mouse_prev[b]; }
int bs_input_pad_down(const bs_input *in, int b) { return ok(b, BS_PAD_BUTTONS) && in->pad[b]; }
int bs_input_pad_pressed(const bs_input *in, int b) { return ok(b, BS_PAD_BUTTONS) && in->pad[b] && !in->pad_prev[b]; }
