#ifndef BS_MIXER_H
#define BS_MIXER_H
/* Software mixer: oscillator voices with ADSR envelopes, rendered to interleaved float stereo.
   Pure C; the platform glue pulls samples from an audio-device callback. */
#define BS_VOICES 32

typedef enum { BS_WAVE_SINE, BS_WAVE_SQUARE, BS_WAVE_SAW, BS_WAVE_TRIANGLE, BS_WAVE_NOISE, BS_WAVE_COUNT } bs_wave;

typedef struct {
    float attack, decay, sustain, release; /* seconds, seconds, level 0..1, seconds */
} bs_adsr;

typedef struct {
    int active;
    unsigned id;      /* increasing start order, used for voice stealing */
    bs_wave wave;
    float freq, slide, volume, pan, duty;
    float phase, time, hold, rel_start_level, level;
    bs_adsr env;
    unsigned noise;
} bs_voice;

typedef struct {
    int rate;
    float master;
    bs_voice v[BS_VOICES];
    unsigned next_id;
    void (*lock)(void *);
    void (*unlock)(void *);
    void *lock_ud;
} bs_mixer;

typedef struct {
    bs_wave wave;
    float freq, duration, volume, pan, slide, duty; /* slide: frequency change in Hz per second */
    bs_adsr env;
} bs_tone;

void bs_mixer_init(bs_mixer *m, int rate);
bs_tone bs_tone_default(void);
int  bs_mixer_play(bs_mixer *m, const bs_tone *t); /* returns voice index */
void bs_mixer_stop_all(bs_mixer *m);
int  bs_mixer_active(const bs_mixer *m);
void bs_mixer_render(bs_mixer *m, float *out, int frames); /* interleaved stereo */
float bs_wave_sample(bs_wave w, float phase, float duty, unsigned *noise);
float bs_adsr_level(const bs_adsr *e, float t, float hold, float *rel_level);
#endif
