#ifndef BS_INPUT_H
#define BS_INPUT_H
/* Raw device state, sampled per fixed simulation step. Platform glue feeds events in;
   scripts read it (and map it to actions). Edges ("pressed"/"released") last one step. */
#define BS_KEYS 512
#define BS_MOUSE_BUTTONS 8
#define BS_PAD_BUTTONS 32
#define BS_PAD_AXES 8
#define BS_TOUCHES 10

typedef enum { BS_DEV_KEYBOARD, BS_DEV_MOUSE, BS_DEV_GAMEPAD, BS_DEV_TOUCH } bs_device;

typedef struct { int id, active; float x, y, sx, sy; } bs_touch; /* normalized 0..1; sx,sy = start */

typedef struct {
    unsigned char key[BS_KEYS], key_prev[BS_KEYS];
    unsigned char mouse[BS_MOUSE_BUTTONS], mouse_prev[BS_MOUSE_BUTTONS];
    unsigned char pad[BS_PAD_BUTTONS], pad_prev[BS_PAD_BUTTONS];
    float axis[BS_PAD_AXES];
    float mouse_x, mouse_y, mouse_dx, mouse_dy, wheel;
    bs_touch touch[BS_TOUCHES];
    unsigned char touch_began[BS_TOUCHES], touch_ended[BS_TOUCHES];
    bs_device last_device;
    int text_len;
    char text[64]; /* UTF-8 text typed during this step */
} bs_input;

void bs_input_init(bs_input *in);
void bs_input_key(bs_input *in, int scancode, int down);
void bs_input_mouse_button(bs_input *in, int button, int down);
void bs_input_mouse_motion(bs_input *in, float x, float y, float dx, float dy);
void bs_input_wheel(bs_input *in, float dy);
void bs_input_pad_button(bs_input *in, int button, int down);
void bs_input_pad_axis(bs_input *in, int axis, float value); /* -1..1, deadzone applied */
void bs_input_touch(bs_input *in, int id, float x, float y, int down);
void bs_input_text(bs_input *in, const char *utf8);
/* Called after each simulation step: edges and deltas restart. */
void bs_input_end_step(bs_input *in);

int bs_input_key_down(const bs_input *in, int sc);
int bs_input_key_pressed(const bs_input *in, int sc);
int bs_input_key_released(const bs_input *in, int sc);
int bs_input_mouse_down(const bs_input *in, int b);
int bs_input_mouse_pressed(const bs_input *in, int b);
int bs_input_pad_down(const bs_input *in, int b);
int bs_input_pad_pressed(const bs_input *in, int b);
#endif
