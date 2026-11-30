#include "utest.h"
#include "audio/mixer.h"
#include <math.h>
#include <string.h>

static int locks;
static void lk(void *ud) { (void)ud; locks++; }

UTEST(mixer, waves) {
    unsigned n = 1;
    ASSERT_NEAR(0.0f, bs_wave_sample(BS_WAVE_SINE, 0, 0.5f, &n), 1e-6f);
    ASSERT_EQ(1.0f, bs_wave_sample(BS_WAVE_SQUARE, 0.2f, 0.5f, &n));
    ASSERT_EQ(-1.0f, bs_wave_sample(BS_WAVE_SQUARE, 0.7f, 0.5f, &n));
    ASSERT_EQ(-1.0f, bs_wave_sample(BS_WAVE_SAW, 0, 0.5f, &n));
    ASSERT_EQ(1.0f, bs_wave_sample(BS_WAVE_TRIANGLE, 0.5f, 0.5f, &n));
    ASSERT_EQ(-1.0f, bs_wave_sample(BS_WAVE_TRIANGLE, 1.0f, 0.5f, &n));
    float a = bs_wave_sample(BS_WAVE_NOISE, 0, 0, &n), b = bs_wave_sample(BS_WAVE_NOISE, 0, 0, &n);
    ASSERT_NE(a, b);
    ASSERT_LE(fabsf(a), 1.0f);
}

UTEST(mixer, envelope) {
    bs_adsr e = {0.1f, 0.1f, 0.5f, 0.2f};
    float rel = 0;
    ASSERT_NEAR(0.5f, bs_adsr_level(&e, 0.05f, 1, &rel), 1e-6f);
    ASSERT_NEAR(0.75f, bs_adsr_level(&e, 0.15f, 1, &rel), 1e-6f);
    ASSERT_NEAR(0.5f, bs_adsr_level(&e, 0.5f, 1, &rel), 1e-6f);
    ASSERT_NEAR(0.25f, bs_adsr_level(&e, 1.1f, 1, &rel), 1e-6f);
    ASSERT_EQ(-1.0f, bs_adsr_level(&e, 1.3f, 1, &rel));
}

UTEST(mixer, render_and_finish) {
    bs_mixer m;
    bs_mixer_init(&m, 1000);
    m.lock = lk; m.unlock = lk;
    bs_tone t = bs_tone_default();
    t.freq = 100; t.duration = 0.05f; t.pan = -1;
    t.env = (bs_adsr){0, 0, 1, 0}; /* clamped to tiny non-zero times */
    ASSERT_EQ(0, bs_mixer_play(&m, &t));
    ASSERT_EQ(1, bs_mixer_active(&m));
    float buf[200];
    bs_mixer_render(&m, buf, 100);
    float left = 0, right = 0;
    for (int i = 0; i < 100; i++) { left += fabsf(buf[i * 2]); right += fabsf(buf[i * 2 + 1]); }
    ASSERT_GT(left, 1.0f);
    ASSERT_LT(right, 1e-3f);
    ASSERT_EQ(0, bs_mixer_active(&m)); /* 0.05 s + release elapsed */
    ASSERT_GT(locks, 1);
}

UTEST(mixer, stealing_slide_clip) {
    bs_mixer m;
    bs_mixer_init(&m, 8000);
    m.master = 100; /* force clipping */
    bs_tone t = bs_tone_default();
    t.wave = (bs_wave)99; /* unknown -> noise */
    t.duty = 2;           /* invalid -> 0.5 */
    t.slide = -10000;     /* frequency floor */
    for (int i = 0; i < BS_VOICES; i++) bs_mixer_play(&m, &t);
    ASSERT_EQ(BS_VOICES, bs_mixer_active(&m));
    int stolen = bs_mixer_play(&m, &t);
    ASSERT_EQ(0, stolen); /* oldest */
    ASSERT_EQ(BS_WAVE_NOISE, m.v[0].wave);
    ASSERT_EQ(0.5f, m.v[0].duty);
    float buf[64];
    bs_mixer_render(&m, buf, 32);
    for (int i = 0; i < 64; i++) ASSERT_LE(fabsf(buf[i]), 1.0f);
    bs_mixer_stop_all(&m);
    ASSERT_EQ(0, bs_mixer_active(&m));
}
