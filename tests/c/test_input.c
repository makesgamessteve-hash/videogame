#include "utest.h"
#include "core/input.h"
#include "core/utf8.h"

UTEST(input, keys_and_edges) {
    bs_input in;
    bs_input_init(&in);
    bs_input_key(&in, 26, 1);
    ASSERT_TRUE(bs_input_key_down(&in, 26));
    ASSERT_TRUE(bs_input_key_pressed(&in, 26));
    bs_input_end_step(&in);
    ASSERT_FALSE(bs_input_key_pressed(&in, 26));
    ASSERT_TRUE(bs_input_key_down(&in, 26));
    bs_input_key(&in, 26, 0);
    ASSERT_TRUE(bs_input_key_released(&in, 26));
    bs_input_key(&in, -1, 1);
    bs_input_key(&in, BS_KEYS, 1);
    ASSERT_FALSE(bs_input_key_down(&in, BS_KEYS));
    ASSERT_FALSE(bs_input_key_pressed(&in, -5));
    ASSERT_FALSE(bs_input_key_released(&in, -5));
    ASSERT_EQ(BS_DEV_KEYBOARD, in.last_device);
}

UTEST(input, mouse_and_pad) {
    bs_input in;
    bs_input_init(&in);
    bs_input_mouse_motion(&in, 10, 20, 3, -2);
    bs_input_mouse_motion(&in, 11, 21, 1, 0);
    ASSERT_EQ(4.0f, in.mouse_dx);
    ASSERT_EQ(BS_DEV_MOUSE, in.last_device);
    bs_input_wheel(&in, 1);
    bs_input_mouse_button(&in, 1, 1);
    ASSERT_TRUE(bs_input_mouse_pressed(&in, 1));
    ASSERT_TRUE(bs_input_mouse_down(&in, 1));
    bs_input_mouse_button(&in, 99, 1);
    bs_input_end_step(&in);
    ASSERT_EQ(0.0f, in.mouse_dx);
    ASSERT_EQ(0.0f, in.wheel);
    ASSERT_FALSE(bs_input_mouse_pressed(&in, 1));
    bs_input_mouse_motion(&in, 11, 21, 0, 0);
    bs_input_pad_button(&in, 0, 1);
    ASSERT_EQ(BS_DEV_GAMEPAD, in.last_device);
    ASSERT_TRUE(bs_input_pad_pressed(&in, 0));
    ASSERT_TRUE(bs_input_pad_down(&in, 0));
    bs_input_pad_button(&in, 99, 1);
    in.last_device = BS_DEV_KEYBOARD;
    bs_input_pad_axis(&in, 0, 0.1f); /* inside the deadzone: no device switch */
    ASSERT_EQ(0.0f, in.axis[0]);
    ASSERT_EQ(BS_DEV_KEYBOARD, in.last_device);
    bs_input_pad_axis(&in, 0, -0.8f);
    ASSERT_EQ(-0.8f, in.axis[0]);
    ASSERT_EQ(BS_DEV_GAMEPAD, in.last_device);
    bs_input_pad_axis(&in, 42, 1);
    ASSERT_FALSE(bs_input_mouse_down(&in, -1));
    ASSERT_FALSE(bs_input_pad_down(&in, 99));
}

UTEST(input, touches) {
    bs_input in;
    bs_input_init(&in);
    bs_input_touch(&in, 7, 0.1f, 0.2f, 0); /* unknown finger lifting: ignored */
    ASSERT_EQ(0, in.touch[0].active);
    bs_input_touch(&in, 7, 0.1f, 0.2f, 1);
    ASSERT_EQ(1, in.touch[0].active);
    ASSERT_EQ(1, in.touch_began[0]);
    bs_input_end_step(&in);
    bs_input_touch(&in, 7, 0.3f, 0.4f, 1);
    ASSERT_EQ(0.3f, in.touch[0].x);
    ASSERT_EQ(0.1f, in.touch[0].sx);
    bs_input_touch(&in, 7, 0.3f, 0.4f, 0);
    ASSERT_EQ(0, in.touch[0].active);
    ASSERT_EQ(1, in.touch_ended[0]);
    bs_input_touch(&in, 8, 0.5f, 0.5f, 1); /* must not reuse slot 0, which still reports 'ended' */
    ASSERT_EQ(1, in.touch_ended[0]);
    ASSERT_EQ(8, in.touch[1].id);
    for (int i = 0; i < BS_TOUCHES + 2; i++) bs_input_touch(&in, 100 + i, 0, 0, 1);
    ASSERT_EQ(BS_DEV_TOUCH, in.last_device);
}

UTEST(input, text) {
    bs_input in;
    bs_input_init(&in);
    bs_input_text(&in, "hé");
    bs_input_text(&in, "!");
    ASSERT_STREQ("hé!", in.text);
    char big[80];
    for (int i = 0; i < 79; i++) big[i] = 'x';
    big[79] = 0;
    bs_input_text(&in, big); /* too long for one step: dropped */
    ASSERT_STREQ("hé!", in.text);
    bs_input_end_step(&in);
    ASSERT_STREQ("", in.text);
}

UTEST(utf8, decode) {
    const char *s = "aä€😀";
    ASSERT_EQ(0x61u, bs_utf8_next(&s));
    ASSERT_EQ(0xE4u, bs_utf8_next(&s));
    ASSERT_EQ(0x20ACu, bs_utf8_next(&s));
    ASSERT_EQ(0x1F600u, bs_utf8_next(&s));
    ASSERT_EQ(0, *s);
    const char *bad = "\xFF" "a";
    ASSERT_EQ(0xFFFDu, bs_utf8_next(&bad));
    ASSERT_EQ('a', *bad);
    const char *cut = "\xC3" "a";
    ASSERT_EQ(0xFFFDu, bs_utf8_next(&cut));
    ASSERT_EQ('a', *cut);
}
