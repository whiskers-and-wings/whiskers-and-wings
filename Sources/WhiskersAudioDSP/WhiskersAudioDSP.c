#include "WhiskersAudioDSP.h"

#include <math.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

#define BUBBLE_RING_CAPACITY 128
#define BUBBLE_RING_MASK (BUBBLE_RING_CAPACITY - 1)
#define BUBBLE_MAX_VOICES 32
#define BUBBLE_MAX_FADE_VOICES 8
#define BUBBLE_STEAL_FADE_SEC 0.008f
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
    float last_l;
    float last_r;
    float fade_out_sec;
} Voice;

struct BubbleAudioSynth {
    double sample_rate;
    float inv_sample_rate;
    uint32_t rng_state;

    SFXEvent ring[BUBBLE_RING_CAPACITY];
    _Atomic uint32_t ring_write;
    _Atomic uint32_t ring_read;

    /* Packed ambient state: bit 0 = enabled, bits 1..3 = world_theme (0..2). */
    _Atomic uint32_t ambient_packed;
    /* Updated only by the audio thread at render time; queried lock-free via whiskers_dsp_is_silent. */
    _Atomic bool render_silent;

    float ambient_gain;
    float ambient_phase[3];
    float ambient_lfo;
    float declick_l;
    float declick_r;
    int32_t steal_cursor;

    Voice voices[BUBBLE_MAX_VOICES];
    Voice fading_voices[BUBBLE_MAX_FADE_VOICES];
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
    int start = dsp->steal_cursor;
    Voice *oldest = &dsp->voices[start];
    float oldest_age = oldest->age_sec;
    int oldest_idx = start;

    for (int offset = 0; offset < BUBBLE_MAX_VOICES; ++offset) {
        int i = (start + offset) % BUBBLE_MAX_VOICES;
        if (!dsp->voices[i].active) {
            return &dsp->voices[i];
        }
        if (dsp->voices[i].age_sec > oldest_age) {
            oldest = &dsp->voices[i];
            oldest_age = dsp->voices[i].age_sec;
            oldest_idx = i;
        }
    }
    dsp->steal_cursor = (oldest_idx + 1) % BUBBLE_MAX_VOICES;
    return oldest;
}

static void retire_stolen_voice(BubbleAudioSynth *dsp, const Voice *stolen) {
    if (!stolen->active || stolen->delay_sec > 0.0f || stolen->age_sec <= 0.0f) {
        return;
    }

    int slot_idx = -1;
    float smallest_remaining = BUBBLE_STEAL_FADE_SEC + 1.0f;
    for (int i = 0; i < BUBBLE_MAX_FADE_VOICES; ++i) {
        if (!dsp->fading_voices[i].active) {
            slot_idx = i;
            break;
        }
        if (dsp->fading_voices[i].fade_out_sec < smallest_remaining) {
            smallest_remaining = dsp->fading_voices[i].fade_out_sec;
            slot_idx = i;
        }
    }

    if (slot_idx < 0) {
        dsp->declick_l += stolen->last_l;
        dsp->declick_r += stolen->last_r;
        return;
    }

    Voice *slot = &dsp->fading_voices[slot_idx];
    if (slot->active) {
        /* Fold any displaced fade tail into the exponential declicker so even extreme bursts stay click-free. */
        dsp->declick_l += slot->last_l;
        dsp->declick_r += slot->last_r;
    }

    *slot = *stolen;
    slot->active = true;
    slot->fade_out_sec = BUBBLE_STEAL_FADE_SEC;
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
    if (v->active) {
        retire_stolen_voice(dsp, v);
    }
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
            /* 12-step ascending botanical glassy-marimba combo scale (45ms wave stagger). */
            static const float marimba[12] = {
                392.00f, 440.00f, 493.88f, 523.25f, 587.33f, 659.25f,
                739.99f, 783.99f, 880.00f, 987.77f, 1046.50f, 1174.66f
            };
            int32_t count = ev.param_a < 1 ? 1 : (ev.param_a > 8 ? 8 : ev.param_a);
            int32_t combo = ev.param_b < 1 ? 1 : (ev.param_b > 12 ? 12 : ev.param_b);
            int base_idx = combo - 1;
            int pops = count > 6 ? 6 : count;
            for (int i = 0; i < pops; ++i) {
                int idx = base_idx + i;
                if (idx > 11) idx = 11;
                float f = marimba[idx];
                float pan = -0.32f + 0.13f * (float)i;
                spawn_voice(dsp, ev.kind, 0.045f * (float)i, 0.105f, f * 0.78f, f * 1.42f, 0.21f, 0.05f, pan);
            }
            if (combo >= 2) {
                float root = marimba[base_idx > 11 ? 11 : base_idx];
                float swell = 0.085f + 0.015f * (float)(combo > 6 ? 6 : combo);
                spawn_voice(dsp, ev.kind, 0.015f, 0.24f, root, root * 1.005f, swell, 0.0f, -0.18f);
                spawn_voice(dsp, ev.kind, 0.025f, 0.26f, root * 1.498f, root * 1.502f, swell * 0.85f, 0.0f, 0.18f);
            }
            break;
        }

        case BUBBLE_SFX_DROP: {
            int32_t count = ev.param_a < 1 ? 1 : (ev.param_a > 5 ? 5 : ev.param_a);
            for (int i = 0; i < count; ++i) {
                float f = pentatonic[(i + 2) & 7] * 1.25f;
                float pan = ((i & 1) == 0 ? -0.3f : 0.3f);
                spawn_voice(dsp, ev.kind, 0.050f * (float)i, 0.14f, f, f * 1.04f, 0.17f, 0.0f, pan);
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
                spawn_voice(dsp, ev.kind, 0.075f * (float)i, 0.28f, chord[i], chord[i], 0.20f, 0.0f, -0.25f + 0.16f * (float)i);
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

        case BUBBLE_SFX_BUCKET: {
            /* Glass-clink marimba chime pitched by bucket index (center 250 bucket rings highest). */
            static const float bucket_freq[5] = { 659.25f, 783.99f, 1046.50f, 783.99f, 659.25f };
            static const float bucket_pan[5] = { -0.45f, -0.22f, 0.0f, 0.22f, 0.45f };
            int idx = ev.param_a < 0 ? 0 : (ev.param_a > 4 ? 4 : ev.param_a);
            float f = bucket_freq[idx];
            spawn_voice(dsp, ev.kind, 0.0f, 0.15f, f, f * 1.015f, 0.20f, 0.02f, bucket_pan[idx]);
            spawn_voice(dsp, ev.kind, 0.008f, 0.12f, f * 1.5f, f * 1.51f, 0.10f, 0.0f, bucket_pan[idx]);
            break;
        }

        case BUBBLE_SFX_FIREBALL:
            spawn_voice(dsp, ev.kind, 0.0f, 0.32f, 210.0f, 78.0f, 0.34f, 0.65f, 0.0f);
            spawn_voice(dsp, ev.kind, 0.02f, 0.26f, 440.0f, 920.0f, 0.18f, 0.40f, 0.0f);
            break;

        case BUBBLE_SFX_ICE_CRACK:
            spawn_voice(dsp, ev.kind, 0.0f, 0.075f, 2200.0f, 1380.0f, 0.18f, 0.25f, -0.15f);
            spawn_voice(dsp, ev.kind, 0.018f, 0.085f, 2850.0f, 1720.0f, 0.15f, 0.18f, 0.15f);
            break;

        case BUBBLE_SFX_LIGHTNING:
            spawn_voice(dsp, ev.kind, 0.0f, 0.22f, 1680.0f, 240.0f, 0.26f, 0.50f, -0.2f);
            spawn_voice(dsp, ev.kind, 0.025f, 0.20f, 1240.0f, 190.0f, 0.22f, 0.45f, 0.2f);
            break;

        case BUBBLE_SFX_ANIMAL_CALL: {
            /* Species-varied gentle sanctuary vocalizations (real-time safe, bounded headroom).
             * param_a = world (0: Grove twitter/huff-quack, 1: Cat trill/purr, 2: Songbird chirp)
             * param_b = species voice index (0..17) for subtle pitch character. */
            int32_t world = ev.param_a < 0 ? 0 : (ev.param_a > 2 ? 2 : ev.param_a);
            int32_t voice_idx = ev.param_b < 0 ? 0 : (ev.param_b % 6);
            float pitch = 0.88f + 0.055f * (float)voice_idx;
            if (world == 0) {
                /* Red Panda Grove: playful bird-like twitter + warm huff-quack */
                spawn_voice(dsp, ev.kind, 0.00f, 0.09f, 780.0f * pitch, 1120.0f * pitch, 0.16f, 0.08f, -0.10f);
                spawn_voice(dsp, ev.kind, 0.10f, 0.11f, 980.0f * pitch, 1340.0f * pitch, 0.15f, 0.06f, 0.10f);
                spawn_voice(dsp, ev.kind, 0.22f, 0.14f, 420.0f * pitch, 310.0f * pitch, 0.14f, 0.20f, 0.0f);
            } else if (world == 1) {
                /* Sunlit Cat Loft: affectionate rising trill + cozy purr hum */
                spawn_voice(dsp, ev.kind, 0.00f, 0.18f, 340.0f * pitch, 590.0f * pitch, 0.18f, 0.05f, -0.06f);
                spawn_voice(dsp, ev.kind, 0.06f, 0.20f, 510.0f * pitch, 740.0f * pitch, 0.12f, 0.03f, 0.08f);
                spawn_voice(dsp, ev.kind, 0.16f, 0.22f, 118.0f * pitch, 112.0f * pitch, 0.16f, 0.10f, 0.0f);
            } else {
                /* Songbird Canopy: bright 3-note melodic chirp */
                spawn_voice(dsp, ev.kind, 0.00f, 0.085f, 1320.0f * pitch, 1880.0f * pitch, 0.15f, 0.02f, -0.15f);
                spawn_voice(dsp, ev.kind, 0.09f, 0.090f, 1660.0f * pitch, 2240.0f * pitch, 0.16f, 0.02f, 0.0f);
                spawn_voice(dsp, ev.kind, 0.19f, 0.130f, 1980.0f * pitch, 1520.0f * pitch, 0.15f, 0.02f, 0.15f);
            }
            break;
        }

        case BUBBLE_SFX_BEAM:
            /* Focused stereo laser sweep + crisp harmonic shimmer (<= 0.34s). */
            spawn_voice(dsp, ev.kind, 0.000f, 0.28f, 1480.0f, 220.0f, 0.28f, 0.16f, -0.14f);
            spawn_voice(dsp, ev.kind, 0.012f, 0.26f, 980.0f, 2160.0f, 0.18f, 0.08f, 0.16f);
            spawn_voice(dsp, ev.kind, 0.000f, 0.20f, 320.0f, 110.0f, 0.22f, 0.04f, 0.0f);
            break;

        case BUBBLE_SFX_SUPER_BEAM:
            /* Wide-stereo multi-octave radiant blast (<= 0.42s). */
            spawn_voice(dsp, ev.kind, 0.000f, 0.38f, 196.0f, 65.4f, 0.30f, 0.28f, -0.22f);
            spawn_voice(dsp, ev.kind, 0.015f, 0.36f, 784.0f, 293.66f, 0.22f, 0.16f, 0.35f);
            spawn_voice(dsp, ev.kind, 0.025f, 0.35f, 1567.98f, 2637.02f, 0.16f, 0.10f, -0.35f);
            spawn_voice(dsp, ev.kind, 0.040f, 0.34f, 1174.66f, 1975.53f, 0.14f, 0.05f, 0.22f);
            break;

        case BUBBLE_SFX_BEAM_READY: {
            /* Celebratory 3-note ascending chime (<= 0.35s total including stagger). */
            static const float chime_notes[3] = { 659.25f, 783.99f, 1046.50f };
            static const float chime_pans[3] = { -0.20f, 0.0f, 0.20f };
            for (int i = 0; i < 3; ++i) {
                float f = chime_notes[i];
                spawn_voice(
                    dsp,
                    ev.kind,
                    0.075f * (float)i,
                    0.17f + 0.01f * (float)i,
                    f,
                    f * 1.008f,
                    0.20f + 0.015f * (float)i,
                    0.0f,
                    chime_pans[i]
                );
            }
            break;
        }

        case BUBBLE_SFX_WOOD_CRACK:
            spawn_voice(dsp, ev.kind, 0.000f, 0.065f, 380.0f, 170.0f, 0.24f, 0.42f, -0.08f);
            spawn_voice(dsp, ev.kind, 0.012f, 0.050f, 620.0f, 290.0f, 0.14f, 0.30f, 0.08f);
            break;

        case BUBBLE_SFX_WOOD_BREAK:
            spawn_voice(dsp, ev.kind, 0.000f, 0.110f, 260.0f, 88.0f, 0.28f, 0.56f, 0.0f);
            spawn_voice(dsp, ev.kind, 0.018f, 0.085f, 540.0f, 210.0f, 0.16f, 0.40f, -0.18f);
            break;

        case BUBBLE_SFX_CLOUD_POOF:
            spawn_voice(dsp, ev.kind, 0.000f, 0.160f, 520.0f, 940.0f, 0.16f, 0.62f, -0.12f);
            spawn_voice(dsp, ev.kind, 0.020f, 0.150f, 760.0f, 1180.0f, 0.12f, 0.52f, 0.12f);
            break;

        case BUBBLE_SFX_BLACK_HOLE:
            spawn_voice(dsp, ev.kind, 0.000f, 0.200f, 440.0f, 82.0f, 0.26f, 0.22f, 0.0f);
            spawn_voice(dsp, ev.kind, 0.015f, 0.180f, 293.66f, 65.4f, 0.18f, 0.18f, -0.15f);
            break;

        case BUBBLE_SFX_PAINT_SPLASH:
            spawn_voice(dsp, ev.kind, 0.000f, 0.095f, 480.0f, 1280.0f, 0.20f, 0.32f, -0.12f);
            spawn_voice(dsp, ev.kind, 0.028f, 0.090f, 720.0f, 1640.0f, 0.16f, 0.22f, 0.14f);
            break;

        case BUBBLE_SFX_PLUS_MOVES:
            spawn_voice(dsp, ev.kind, 0.000f, 0.110f, 523.25f, 659.25f, 0.20f, 0.0f, -0.10f);
            spawn_voice(dsp, ev.kind, 0.060f, 0.150f, 783.99f, 1046.50f, 0.22f, 0.0f, 0.10f);
            break;

        case BUBBLE_SFX_MINUS_MOVES:
            spawn_voice(dsp, ev.kind, 0.000f, 0.120f, 349.23f, 261.63f, 0.20f, 0.08f, 0.0f);
            spawn_voice(dsp, ev.kind, 0.080f, 0.160f, 261.63f, 174.61f, 0.20f, 0.10f, 0.0f);
            break;

        case BUBBLE_SFX_BOOSTER_EQUIP:
            spawn_voice(dsp, ev.kind, 0.000f, 0.090f, 587.33f, 880.00f, 0.18f, 0.04f, -0.08f);
            spawn_voice(dsp, ev.kind, 0.020f, 0.110f, 880.00f, 1174.66f, 0.16f, 0.02f, 0.08f);
            break;

        case BUBBLE_SFX_FIREBALL_READY:
            spawn_voice(dsp, ev.kind, 0.000f, 0.150f, 523.25f, 783.99f, 0.22f, 0.10f, -0.15f);
            spawn_voice(dsp, ev.kind, 0.065f, 0.180f, 783.99f, 1318.51f, 0.22f, 0.08f, 0.15f);
            break;

        case BUBBLE_SFX_FINALE_LAUNCH:
            spawn_voice(dsp, ev.kind, 0.000f, 0.110f, 320.0f, 920.0f, 0.18f, 0.24f, ((ev.param_a & 1) == 0 ? -0.22f : 0.22f));
            break;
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
    atomic_init(&dsp->ambient_packed, 0);
    atomic_init(&dsp->render_silent, true);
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

void bubble_audio_set_ambient(BubbleAudioSynth *dsp, bool enabled, int32_t world_theme) {
    if (!dsp) return;
    uint32_t w = (world_theme < 0) ? 0u : ((world_theme > 2) ? 2u : (uint32_t)world_theme);
    uint32_t packed = (enabled ? 1u : 0u) | (w << 1u);
    atomic_store_explicit(&dsp->ambient_packed, packed, memory_order_release);
}

bool whiskers_dsp_is_silent(const WhiskersAudioDSP *dsp) {
    if (!dsp) return true;
    /* C11 atomic_load_explicit takes a non-const atomic pointer (relaxed in C17 DR 459). */
    WhiskersAudioDSP *mutable_dsp = (WhiskersAudioDSP *)dsp;
    uint32_t read_idx = atomic_load_explicit(&mutable_dsp->ring_read, memory_order_acquire);
    uint32_t write_idx = atomic_load_explicit(&mutable_dsp->ring_write, memory_order_acquire);
    if (write_idx != read_idx) {
        return false;
    }
    uint32_t amb_packed = atomic_load_explicit(&mutable_dsp->ambient_packed, memory_order_acquire);
    if ((amb_packed & 1u) != 0u) {
        return false;
    }
    return atomic_load_explicit(&mutable_dsp->render_silent, memory_order_acquire);
}

static inline void render_voice_sample(
    BubbleAudioSynth *dsp,
    Voice *v,
    float dt,
    float lp_alpha,
    float fade_scale,
    float *mix_l,
    float *mix_r
) {
    if (!v->active) return;

    if (v->delay_sec > 0.0f) {
        v->delay_sec -= dt;
        v->last_l = 0.0f;
        v->last_r = 0.0f;
        return;
    }

    float t = v->age_sec / v->duration_sec;
    if (t >= 1.0f) {
        v->active = false;
        v->last_l = 0.0f;
        v->last_r = 0.0f;
        return;
    }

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

    float out = sample * env * v->gain * fade_scale;
    float pan_l = 0.70710678f * (1.0f - 0.5f * v->pan);
    float pan_r = 0.70710678f * (1.0f + 0.5f * v->pan);
    float out_l = out * pan_l;
    float out_r = out * pan_r;
    v->last_l = out_l;
    v->last_r = out_r;
    *mix_l += out_l;
    *mix_r += out_r;

    v->age_sec += dt;
}

void bubble_audio_render(BubbleAudioSynth *dsp, float *left, float *right, int32_t frame_count) {
    if (!left || !right || frame_count <= 0) return;
    if (!dsp) {
        memset(left, 0, (size_t)frame_count * sizeof(float));
        memset(right, 0, (size_t)frame_count * sizeof(float));
        return;
    }

    /* Drain lock-free SPSC queue at block start. Mark non-silent BEFORE publishing ring_read
     * so whiskers_dsp_is_silent() cannot observe an empty queue paired with a stale silent flag. */
    uint32_t read_idx = atomic_load_explicit(&dsp->ring_read, memory_order_relaxed);
    uint32_t write_idx = atomic_load_explicit(&dsp->ring_write, memory_order_acquire);
    if (read_idx != write_idx) {
        atomic_store_explicit(&dsp->render_silent, false, memory_order_release);
        while (read_idx != write_idx) {
            SFXEvent ev = dsp->ring[read_idx & BUBBLE_RING_MASK];
            read_idx += 1u;
            trigger_event(dsp, ev);
        }
        atomic_store_explicit(&dsp->ring_read, read_idx, memory_order_release);
    }

    uint32_t amb_packed = atomic_load_explicit(&dsp->ambient_packed, memory_order_acquire);
    bool amb_on = (amb_packed & 1u) != 0u;
    uint32_t world = (amb_packed >> 1u) & 3u;
    if (world > 2u) world = 0u;

    /* World-tuned gentle triads (Hz): Red Panda Grove, Sunlit Cat Loft, Songbird Canopy. */
    static const float pad_freqs[3][3] = {
        { 130.81f, 196.00f, 293.66f }, /* C3, G3, D4 */
        { 146.83f, 220.00f, 329.63f }, /* D3, A3, E4 */
        { 110.00f, 164.81f, 246.94f }  /* A2, E3, B3 */
    };

    const float dt = dsp->inv_sample_rate;
    const float lp_alpha = 1.0f - expf(-BUBBLE_TWO_PI * 1400.0f * dt);
    const float amb_target = amb_on ? 0.036f : 0.0f;
    const float amb_tau = amb_on ? 0.12f : 0.032f;
    const float amb_smooth = 1.0f - expf(-dt / amb_tau);
    const float declick_decay = expf(-dt / 0.004f);

    for (int32_t frame = 0; frame < frame_count; ++frame) {
        float mix_l = 0.0f;
        float mix_r = 0.0f;

        /* Optional whisper-soft ambient pad. */
        dsp->ambient_gain = flush_denormal(dsp->ambient_gain + amb_smooth * (amb_target - dsp->ambient_gain));
        if (!amb_on && dsp->ambient_gain <= 1e-6f) {
            dsp->ambient_gain = 0.0f;
        }
        if (dsp->ambient_gain > 1e-6f) {
            dsp->ambient_lfo += BUBBLE_TWO_PI * 0.09f * dt;
            if (dsp->ambient_lfo >= BUBBLE_TWO_PI) dsp->ambient_lfo -= BUBBLE_TWO_PI;
            float breath = 0.80f + 0.20f * sinf(dsp->ambient_lfo);
            float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f;
            for (int k = 0; k < 3; ++k) {
                dsp->ambient_phase[k] += BUBBLE_TWO_PI * pad_freqs[world][k] * dt;
                if (dsp->ambient_phase[k] >= BUBBLE_TWO_PI) dsp->ambient_phase[k] -= BUBBLE_TWO_PI;
            }
            s0 = sinf(dsp->ambient_phase[0]);
            s1 = sinf(dsp->ambient_phase[1]);
            s2 = sinf(dsp->ambient_phase[2]);
            float g = dsp->ambient_gain * breath * 0.45f;
            mix_l += (s0 + 0.72f * s1 + 0.42f * s2) * g;
            mix_r += (s0 + 0.42f * s1 + 0.72f * s2) * g;
        }

        for (int i = 0; i < BUBBLE_MAX_VOICES; ++i) {
            render_voice_sample(dsp, &dsp->voices[i], dt, lp_alpha, 1.0f, &mix_l, &mix_r);
        }

        for (int i = 0; i < BUBBLE_MAX_FADE_VOICES; ++i) {
            Voice *fv = &dsp->fading_voices[i];
            if (!fv->active) continue;
            if (fv->fade_out_sec <= 0.0f) {
                fv->active = false;
                fv->last_l = 0.0f;
                fv->last_r = 0.0f;
                continue;
            }
            float fade_scale = fv->fade_out_sec / BUBBLE_STEAL_FADE_SEC;
            if (fade_scale > 1.0f) fade_scale = 1.0f;
            render_voice_sample(dsp, fv, dt, lp_alpha, fade_scale, &mix_l, &mix_r);
            fv->fade_out_sec -= dt;
            if (fv->fade_out_sec <= 0.0f) {
                fv->active = false;
                fv->last_l = 0.0f;
                fv->last_r = 0.0f;
            }
        }

        if (dsp->declick_l != 0.0f || dsp->declick_r != 0.0f) {
            mix_l += dsp->declick_l;
            mix_r += dsp->declick_r;
            dsp->declick_l = flush_denormal(dsp->declick_l * declick_decay);
            dsp->declick_r = flush_denormal(dsp->declick_r * declick_decay);
            if (fabsf(dsp->declick_l) < 1e-6f) dsp->declick_l = 0.0f;
            if (fabsf(dsp->declick_r) < 1e-6f) dsp->declick_r = 0.0f;
        }

        left[frame] = flush_denormal(soft_limit(mix_l));
        right[frame] = flush_denormal(soft_limit(mix_r));
    }

    bool any_active = amb_on || (dsp->ambient_gain > 1e-6f) ||
                      (dsp->declick_l != 0.0f) || (dsp->declick_r != 0.0f);
    if (!any_active) {
        for (int i = 0; i < BUBBLE_MAX_VOICES; ++i) {
            if (dsp->voices[i].active) {
                any_active = true;
                break;
            }
        }
    }
    if (!any_active) {
        for (int i = 0; i < BUBBLE_MAX_FADE_VOICES; ++i) {
            if (dsp->fading_voices[i].active) {
                any_active = true;
                break;
            }
        }
    }
    atomic_store_explicit(&dsp->render_silent, !any_active, memory_order_release);
}
