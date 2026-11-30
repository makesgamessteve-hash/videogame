#include "audio/mixer.h"
#include <SDL3/SDL.h>
#include <math.h>
#include <string.h>

#define TWO_PI 6.28318530718f

static void lock(bs_mixer *m) { if (m->lock) m->lock(m->lock_ud); }
static void unlock(bs_mixer *m) { if (m->unlock) m->unlock(m->lock_ud); }

void bs_mixer_init(bs_mixer *m, int rate) {
    memset(m, 0, sizeof *m);
    m->rate = rate;
    m->master = 0.5f;
    m->echo_len = rate / 4 < BS_ECHO_MAX ? rate / 4 : BS_ECHO_MAX; /* a quarter second */
    m->echo = SDL_calloc(2 * BS_ECHO_MAX, sizeof(float));
    static const float comb_ms[BS_COMBS] = {29.7f, 37.1f, 41.1f, 43.7f};
    for (int i = 0; i < BS_COMBS; i++) {
        m->comb_len[i] = (int)(comb_ms[i] * (float)rate / 1000.0f) + 1;
        m->comb[i] = SDL_calloc((size_t)m->comb_len[i], sizeof(float));
    }
}

void bs_mixer_free(bs_mixer *m) {
    SDL_free(m->echo);
    for (int i = 0; i < BS_COMBS; i++) SDL_free(m->comb[i]);
    m->echo = NULL;
    for (int i = 0; i < BS_COMBS; i++) m->comb[i] = NULL;
}

bs_tone bs_tone_default(void) {
    bs_tone t = {BS_WAVE_SQUARE, 440, 0.1f, 0.5f, 0, 0, 0.5f, {0.005f, 0.05f, 0.7f, 0.08f}, {0, 0, 0, 0, 0, 0, 0, 0}};
    return t;
}

float bs_wave_sample(bs_wave w, float p, float duty, unsigned *noise) {
    switch (w) {
    case BS_WAVE_SINE: return sinf(p * TWO_PI);
    case BS_WAVE_SQUARE: return p < duty ? 1.0f : -1.0f;
    case BS_WAVE_SAW: return 2.0f * p - 1.0f;
    case BS_WAVE_TRIANGLE: return p < 0.5f ? 4.0f * p - 1.0f : 3.0f - 4.0f * p;
    default:
        *noise ^= *noise << 13; *noise ^= *noise >> 17; *noise ^= *noise << 5; /* xorshift32 */
        return (float)(*noise & 0xFFFF) / 32767.5f - 1.0f;
    }
}

/* Envelope at time t for a note held `hold` seconds. rel_level is the level when release began. */
float bs_adsr_level(const bs_adsr *e, float t, float hold, float *rel_level) {
    if (t < hold) {
        float l;
        if (t < e->attack) l = t / e->attack;
        else if (t < e->attack + e->decay) l = 1.0f - (1.0f - e->sustain) * (t - e->attack) / e->decay;
        else l = e->sustain;
        *rel_level = l;
        return l;
    }
    float r = t - hold;
    return r >= e->release ? -1.0f : *rel_level * (1.0f - r / e->release);
}

int bs_mixer_play(bs_mixer *m, const bs_tone *t) {
    lock(m);
    int slot = 0;
    for (int i = 0; i < BS_VOICES; i++) {
        if (!m->v[i].active) { slot = i; break; }
        if (m->v[i].id < m->v[slot].id) slot = i; /* steal the oldest */
    }
    bs_voice *v = &m->v[slot];
    memset(v, 0, sizeof *v);
    v->active = 1;
    v->id = ++m->next_id;
    v->wave = t->wave < BS_WAVE_COUNT ? t->wave : BS_WAVE_NOISE;
    v->freq = t->freq;
    v->slide = t->slide;
    v->volume = t->volume;
    v->pan = t->pan;
    v->duty = t->duty > 0 && t->duty < 1 ? t->duty : 0.5f;
    v->hold = t->duration;
    v->env = t->env;
    v->fx = t->fx;
    if (v->env.attack <= 0) v->env.attack = 1e-4f;
    if (v->env.decay <= 0) v->env.decay = 1e-4f;
    if (v->env.release <= 0) v->env.release = 1e-4f;
    v->noise = 0x9E3779B9u ^ v->id;
    unlock(m);
    return slot;
}

void bs_mixer_stop_all(bs_mixer *m) {
    lock(m);
    for (int i = 0; i < BS_VOICES; i++) m->v[i].active = 0;
    unlock(m);
}

int bs_mixer_active(const bs_mixer *m) {
    int n = 0;
    for (int i = 0; i < BS_VOICES; i++) n += m->v[i].active;
    return n;
}

/* One sample of a voice (before panning), with FM, vibrato, filter and bitcrusher. */
static float voice_sample(bs_voice *v, float dt) {
    const bs_synth *fx = &v->fx;
    float p = v->phase;
    if (fx->fm_depth > 0) {
        p += fx->fm_depth * sinf(TWO_PI * v->mod_phase);
        p -= floorf(p);
    }
    float s = bs_wave_sample(v->wave, p, v->duty, &v->noise);
    if (fx->cutoff > 0) { /* one-pole low-pass: cutoff 1 = darkest */
        float k = 1.0f - fx->cutoff * 0.98f;
        v->lp += k * (s - v->lp);
        s = v->lp;
    }
    if (fx->crush >= 1) {
        float levels = powf(2.0f, fx->crush < 12 ? fx->crush : 12) * 0.5f;
        s = floorf(s * levels + 0.5f) / levels;
    }
    float freq = v->freq + v->slide * v->time;
    if (fx->lfo_depth > 0) freq *= powf(2.0f, fx->lfo_depth * sinf(TWO_PI * fx->lfo_rate * v->time) / 12.0f);
    if (freq < 1.0f) freq = 1.0f;
    v->phase += freq * dt;
    v->phase -= floorf(v->phase);
    if (fx->fm_depth > 0) {
        v->mod_phase += freq * (fx->fm_ratio > 0 ? fx->fm_ratio : 1.0f) * dt;
        v->mod_phase -= floorf(v->mod_phase);
    }
    v->time += dt;
    return s;
}

void bs_mixer_render(bs_mixer *m, float *out, int frames) {
    memset(out, 0, sizeof(float) * 2 * (size_t)frames);
    float dt = 1.0f / (float)m->rate;
    float *sends = SDL_stack_alloc(float, (size_t)frames * 2); /* [echo, reverb] per frame */
    memset(sends, 0, sizeof(float) * 2 * (size_t)frames);
    for (int i = 0; i < BS_VOICES; i++) {
        bs_voice *v = &m->v[i];
        if (!v->active) continue;
        float gl = sqrtf(0.5f * (1.0f - v->pan)), gr = sqrtf(0.5f * (1.0f + v->pan));
        for (int f = 0; f < frames; f++) {
            float env = bs_adsr_level(&v->env, v->time, v->hold, &v->rel_start_level);
            if (env < 0) { v->active = 0; break; }
            float s = voice_sample(v, dt) * env * v->volume * m->master;
            out[f * 2] += s * gl;
            out[f * 2 + 1] += s * gr;
            sends[f * 2] += s * v->fx.delay;
            sends[f * 2 + 1] += s * v->fx.reverb;
        }
    }
    if (m->echo) {
        for (int f = 0; f < frames; f++) {
            /* echo: a quarter-second ping that fades */
            float *e = &m->echo[m->echo_pos * 2];
            float el = e[0], er = e[1];
            e[0] = sends[f * 2] + er * 0.45f; /* cross-feed for a little ping-pong */
            e[1] = sends[f * 2] * 0.5f + el * 0.45f;
            m->echo_pos = (m->echo_pos + 1) % m->echo_len;
            /* reverb: parallel damped combs */
            float rv = 0, in = sends[f * 2 + 1];
            for (int c = 0; c < BS_COMBS; c++) {
                float y = m->comb[c][m->comb_pos[c]];
                m->comb_lp[c] += 0.4f * (y - m->comb_lp[c]);
                m->comb[c][m->comb_pos[c]] = in + m->comb_lp[c] * 0.78f;
                m->comb_pos[c] = (m->comb_pos[c] + 1) % m->comb_len[c];
                rv += y;
            }
            out[f * 2] += el + rv * 0.25f;
            out[f * 2 + 1] += er + rv * 0.25f;
        }
    }
    SDL_stack_free(sends);
    for (int f = 0; f < frames * 2; f++) out[f] = out[f] > 1 ? 1 : out[f] < -1 ? -1 : out[f];
}
