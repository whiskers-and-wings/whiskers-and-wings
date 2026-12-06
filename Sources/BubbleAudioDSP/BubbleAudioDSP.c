#include "BubbleAudioDSP.h"

#include <math.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

#define BUBBLE_RING_CAPACITY 64
#define BUBBLE_RING_MASK (BUBBLE_RING_CAPACITY - 1)
#define BUBBLE_MAX_VOICES 16
#define BUBBLE_TWO_PI 6.28318530717958647692f

typedef struct SFXEvent {
    int32_t kind;
    int32_t param_a;
    int32_t param_b;
} SFXEvent;

typedef struct Voice {
    bool active;
    int32_t kind;
    float age_sec;
    float duration_sec;
    float delay_sec;
    float phase;
    float phase2;
    float start_freq;
    float end_freq;
    float gain;
    float noise_amount;
    float lp_state;
    float pan;
    int32_t note_index;
} Voice;

struct BubbleAudioSynth {
    double sample_rate;
    float inv_sample_rate;
    uint32_t rng_state;

    SFXEvent ring[BUBBLE_RING_CAPACITY];
    _Atomic uint32_t ring_write;
    _Atomic uint32_t ring_read;

    Voice voices[BUBBLE_MAX_VOICES];
};

static inline float flush_denormal(float x) {
    return (fabsf(x) < 1e-24f) ? 0.0f : x;
}

static inline float soft_limit(float x) {
    /* Linear below 0.65, smooth asymptotic ceiling strictly below 0.92. */
    float ax = fabsf(x);
    if (ax <= 0.65f) {
        return x;
    }
    float excess = ax - 0.65f;
    float shaped = 0.65f + (0.27f * excess) / (0.27f + excess);
    return (x < 0.0f) ? -shaped : shaped;
}

static inline float next_noise(BubbleAudioSynth *dsp) {
    uint32_t x = dsp->rng_state;
    if (x == 0) x = 0x6D2B79F5u;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    dsp->rng_state = x;
    return ((float)(x >> 8) * (1.0f / 8388608.0f)) - 1.0f;
}

static Voice *allocate_voice(BubbleAudioSynth *dsp) {
    Voice *oldest = &dsp->voices[0];
    for (int i = 0; i < BUBBLE_MAX_VOICES; ++i) {
        if (!dsp->voices[i].active) {
            return &dsp->voices[i];
        }
        if (dsp->voices[i].age_sec > oldest->age_sec) {
            oldest = &dsp->voices[i];
        }
    }
    return oldest;
}

static void spawn_voice(
    BubbleAudioSynth *dsp,
    int32_t kind,
    float delay_sec,
    float duration_sec,
    float start_freq,
    float end_freq,
    float gain,
    float noise_amount,
    float pan
) {
    Voice *v = allocate_voice(dsp);
    memset(v, 0, sizeof(*v));
    v->active = true;
    v->kind = kind;
    v->delay_sec = delay_sec;
    v->duration_sec = duration_sec;
    v->start_freq = start_freq;
    v->end_freq = end_freq;
    v->gain = gain;
    v->noise_amount = noise_amount;
    v->pan = pan;
}

static void trigger_event(BubbleAudioSynth *dsp, SFXEvent ev) {
    static const float pentatonic[8] = {
        392.00f, 440.00f, 493.88f, 587.33f, 659.25f, 783.99f, 880.00f, 1046.50f
    };

    switch ((BubbleSFXKind)ev.kind) {
        case BUBBLE_SFX_LAUNCH:
            spawn_voice(dsp, ev.kind, 0.0f, 0.080f, 240.0f, 640.0f, 0.24f, 0.22f, 0.0f);
            break;

        case BUBBLE_SFX_BOUNCE:
            spawn_voice(dsp, ev.kind, 0.0f, 0.048f, 920.0f, 520.0f, 0.22f, 0.08f, 0.0f);
            break;

        case BUBBLE_SFX_SNAP:
            spawn_voice(dsp, ev.kind, 0.0f, 0.055f, 340.0f, 220.0f, 0.20f, 0.05f, 0.0f);
            break;

        case BUBBLE_SFX_POP: {
            int32_t count = ev.param_a < 1 ? 1 : (ev.param_a > 6 ? 6 : ev.param_a);
            int32_t combo = ev.param_b < 1 ? 1 : (ev.param_b > 6 ? 6 : ev.param_b);
            int base_idx = (combo - 1);
            if (base_idx > 5) base_idx = 5;
            int pops = count > 4 ? 4 : count;
            for (int i = 0; i < pops; ++i) {
                int idx = base_idx + i;
                if (idx > 7) idx = 7;
                float f = pentatonic[idx];
                float pan = -0.25f + 0.16f * (float)i;
                spawn_voice(dsp, ev.kind, 0.032f * (float)i, 0.095f, f * 0.72f, f * 1.48f, 0.24f, 0.06f, pan);
            }
            break;
        }

        case BUBBLE_SFX_DROP: {
            int32_t count = ev.param_a < 1 ? 1 : (ev.param_a > 5 ? 5 : ev.param_a);
            for (int i = 0; i < count; ++i) {
                float f = pentatonic[(i + 2) & 7] * 1.25f;
                float pan = ((i & 1) == 0 ? -0.3f : 0.3f);
                spawn_voice(dsp, ev.kind, 0.055f * (float)i, 0.14f, f, f * 1.04f, 0.18f, 0.0f, pan);
            }
            break;
        }

        case BUBBLE_SFX_BOMB:
            spawn_voice(dsp, ev.kind, 0.0f, 0.26f, 155.0f, 42.0f, 0.42f, 0.55f, 0.0f);
            spawn_voice(dsp, ev.kind, 0.01f, 0.18f, 320.0f, 90.0f, 0.22f, 0.30f, 0.0f);
            break;

        case BUBBLE_SFX_CEILING:
            spawn_voice(dsp, ev.kind, 0.0f, 0.20f, 118.0f, 64.0f, 0.30f, 0.35f, 0.0f);
            break;

        case BUBBLE_SFX_SWAP:
            spawn_voice(dsp, ev.kind, 0.0f, 0.036f, 560.0f, 740.0f, 0.14f, 0.0f, 0.0f);
            break;

        case BUBBLE_SFX_WIN: {
            static const float chord[4] = { 523.25f, 659.25f, 783.99f, 1046.50f };
            for (int i = 0; i < 4; ++i) {
                spawn_voice(dsp, ev.kind, 0.075f * (float)i, 0.26f, chord[i], chord[i], 0.20f, 0.0f, -0.25f + 0.16f * (float)i);
            }
            break;
        }

        case BUBBLE_SFX_LOSE: {
            static const float notes[3] = { 392.00f, 329.63f, 246.94f };
            for (int i = 0; i < 3; ++i) {
                spawn_voice(dsp, ev.kind, 0.11f * (float)i, 0.24f, notes[i], notes[i] * 0.95f, 0.20f, 0.0f, 0.0f);
            }
            break;
        }
    }
}

BubbleAudioSynth *bubble_audio_create(double sample_rate, uint32_t seed) {
    if (!(sample_rate >= 8000.0 && sample_rate <= 384000.0)) {
        sample_rate = 48000.0;
    }
    BubbleAudioSynth *dsp = (BubbleAudioSynth *)calloc(1, sizeof(BubbleAudioSynth));
    if (!dsp) return NULL;
    dsp->sample_rate = sample_rate;
    dsp->inv_sample_rate = (float)(1.0 / sample_rate);
    dsp->rng_state = seed != 0 ? seed : 0xB0BB1E01u;
    atomic_init(&dsp->ring_write, 0);
    atomic_init(&dsp->ring_read, 0);
    return dsp;
}

void bubble_audio_destroy(BubbleAudioSynth *dsp) {
    free(dsp);
}

bool bubble_audio_enqueue(BubbleAudioSynth *dsp, BubbleSFXKind kind, int32_t param_a, int32_t param_b) {
    if (!dsp) return false;
    uint32_t write_idx = atomic_load_explicit(&dsp->ring_write, memory_order_relaxed);
    uint32_t read_idx = atomic_load_explicit(&dsp->ring_read, memory_order_acquire);
    if ((write_idx - read_idx) >= BUBBLE_RING_CAPACITY) {
        return false;
    }
    SFXEvent ev;
    ev.kind = (int32_t)kind;
    ev.param_a = param_a;
    ev.param_b = param_b;
    dsp->ring[write_idx & BUBBLE_RING_MASK] = ev;
    atomic_store_explicit(&dsp->ring_write, write_idx + 1u, memory_order_release);
    return true;
}

void bubble_audio_render(BubbleAudioSynth *dsp, float *left, float *right, int32_t frame_count) {
    if (!left || !right || frame_count <= 0) return;
    if (!dsp) {
        memset(left, 0, (size_t)frame_count * sizeof(float));
        memset(right, 0, (size_t)frame_count * sizeof(float));
        return;
    }

    /* Drain lock-free SPSC queue at block start. */
    uint32_t read_idx = atomic_load_explicit(&dsp->ring_read, memory_order_relaxed);
    uint32_t write_idx = atomic_load_explicit(&dsp->ring_write, memory_order_acquire);
    while (read_idx != write_idx) {
        SFXEvent ev = dsp->ring[read_idx & BUBBLE_RING_MASK];
        read_idx += 1u;
        trigger_event(dsp, ev);
    }
    atomic_store_explicit(&dsp->ring_read, read_idx, memory_order_release);

    const float dt = dsp->inv_sample_rate;
    const float lp_alpha = 1.0f - expf(-BUBBLE_TWO_PI * 1400.0f * dt);

    for (int32_t frame = 0; frame < frame_count; ++frame) {
        float mix_l = 0.0f;
        float mix_r = 0.0f;

        for (int i = 0; i < BUBBLE_MAX_VOICES; ++i) {
            Voice *v = &dsp->voices[i];
            if (!v->active) continue;

            if (v->delay_sec > 0.0f) {
                v->delay_sec -= dt;
                continue;
            }

            float t = v->age_sec / v->duration_sec;
            if (t >= 1.0f) {
                v->active = false;
                continue;
            }

            /* Fast attack + smooth exponential release envelope. */
            float attack = (v->age_sec < 0.004f) ? (v->age_sec / 0.004f) : 1.0f;
            float release = expf(-4.6f * t) * (1.0f - t);
            float env = attack * release;

            float freq = v->start_freq + (v->end_freq - v->start_freq) * t;
            v->phase += BUBBLE_TWO_PI * freq * dt;
            if (v->phase >= BUBBLE_TWO_PI) v->phase -= BUBBLE_TWO_PI;
            v->phase2 += BUBBLE_TWO_PI * (freq * 2.0f) * dt;
            if (v->phase2 >= BUBBLE_TWO_PI) v->phase2 -= BUBBLE_TWO_PI;

            float tone = sinf(v->phase) + 0.22f * sinf(v->phase2) * (1.0f - t);
            float sample = tone;

            if (v->noise_amount > 0.0f) {
                float raw_noise = next_noise(dsp);
                v->lp_state = flush_denormal(v->lp_state + lp_alpha * (raw_noise - v->lp_state));
                sample = sample * (1.0f - v->noise_amount * 0.5f) + v->lp_state * v->noise_amount;
            }

            float out = sample * env * v->gain;
            float pan_l = 0.70710678f * (1.0f - 0.5f * v->pan);
            float pan_r = 0.70710678f * (1.0f + 0.5f * v->pan);
            mix_l += out * pan_l;
            mix_r += out * pan_r;

            v->age_sec += dt;
        }

        left[frame] = flush_denormal(soft_limit(mix_l));
        right[frame] = flush_denormal(soft_limit(mix_r));
    }
}
