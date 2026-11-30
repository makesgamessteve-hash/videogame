#ifndef BS_MIXER_H
#define BS_MIXER_H
/* Software mixer: oscillator voices with ADSR envelopes, rendered to interleaved float stereo.
   Pure C; the platform glue pulls samples from an audio-device callback. */
#define BS_VOICES 32

typedef enum { BS_WAVE_SINE, BS_WAVE_SQUARE, BS_WAVE_SAW, BS_WAVE_TRIANGLE, BS_WAVE_NOISE, BS_WAVE_COUNT } bs_wave;

typedef struct {
    float attack, decay, sustain, release; /* seconds, seconds, level 0..1, seconds */
} bs_adsr;

/* Synth v2 voice options (all 0 = off). */
typedef struct {
    float fm_ratio, fm_depth;    /* 2-operator FM: modulator at freq*ratio, depth in cycles */
    float lfo_rate, lfo_depth;   /* vibrato: Hz, semitones */
    float cutoff;                /* low-pass 0..1 (0 = open) */
    float crush;                 /* bitcrusher: bits (0 = off, 2..12) */
    float delay, reverb;         /* sends to the echo and reverb buses, 0..1 */
} bs_synth;

typedef struct {
    int active;
    unsigned id;      /* increasing start order, used for voice stealing */
    bs_wave wave;
    float freq, slide, volume, pan, duty;
    float phase, time, hold, rel_start_level, level;
    float mod_phase, lp;
    bs_adsr env;
    bs_synth fx;
    unsigned noise;
} bs_voice;

#define BS_ECHO_MAX 24000   /* samples of echo line (0.5 s at 48 kHz) */
#define BS_COMBS 4

typedef struct {
    int rate;
    float master;
    bs_voice v[BS_VOICES];
    unsigned next_id;
    float *echo;                       /* stereo echo line, 2 * BS_ECHO_MAX */
    int echo_pos, echo_len;
    float *comb[BS_COMBS];             /* reverb: parallel comb filters (mono) */
    int comb_len[BS_COMBS], comb_pos[BS_COMBS];
    float comb_lp[BS_COMBS];
    void (*lock)(void *);
    void (*unlock)(void *);
    void *lock_ud;
} bs_mixer;

typedef struct {
    bs_wave wave;
    float freq, duration, volume, pan, slide, duty; /* slide: frequency change in Hz per second */
    bs_adsr env;
    bs_synth fx;
} bs_tone;

void bs_mixer_init(bs_mixer *m, int rate);
void bs_mixer_free(bs_mixer *m);
bs_tone bs_tone_default(void);
int  bs_mixer_play(bs_mixer *m, const bs_tone *t); /* returns voice index */
void bs_mixer_stop_all(bs_mixer *m);
int  bs_mixer_active(const bs_mixer *m);
void bs_mixer_render(bs_mixer *m, float *out, int frames); /* interleaved stereo */
float bs_wave_sample(bs_wave w, float phase, float duty, unsigned *noise);
float bs_adsr_level(const bs_adsr *e, float t, float hold, float *rel_level);
#endif
