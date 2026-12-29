#ifndef WHISKERS_AUDIO_DSP_H
#define WHISKERS_AUDIO_DSP_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum BubbleSFXKind {
    BUBBLE_SFX_LAUNCH = 0,
    BUBBLE_SFX_BOUNCE = 1,
    BUBBLE_SFX_SNAP = 2,
    BUBBLE_SFX_POP = 3,
    BUBBLE_SFX_DROP = 4,
    BUBBLE_SFX_BOMB = 5,
    BUBBLE_SFX_CEILING = 6,
    BUBBLE_SFX_SWAP = 7,
    BUBBLE_SFX_WIN = 8,
    BUBBLE_SFX_LOSE = 9,
    BUBBLE_SFX_BUCKET = 10,
    BUBBLE_SFX_FIREBALL = 11,
    BUBBLE_SFX_ICE_CRACK = 12,
    BUBBLE_SFX_LIGHTNING = 13,
    BUBBLE_SFX_ANIMAL_CALL = 14,
    BUBBLE_SFX_BEAM = 15,
    BUBBLE_SFX_SUPER_BEAM = 16,
    BUBBLE_SFX_BEAM_READY = 17,
    BUBBLE_SFX_WOOD_CRACK = 18,
    BUBBLE_SFX_WOOD_BREAK = 19,
    BUBBLE_SFX_CLOUD_POOF = 20,
    BUBBLE_SFX_BLACK_HOLE = 21,
    BUBBLE_SFX_PAINT_SPLASH = 22,
    BUBBLE_SFX_PLUS_MOVES = 23,
    BUBBLE_SFX_MINUS_MOVES = 24,
    BUBBLE_SFX_BOOSTER_EQUIP = 25,
    BUBBLE_SFX_FIREBALL_READY = 26,
    BUBBLE_SFX_FINALE_LAUNCH = 27
} BubbleSFXKind;

typedef struct BubbleAudioSynth BubbleAudioSynth;
typedef BubbleAudioSynth WhiskersAudioDSP;

/// Allocates and initializes a preallocated, real-time-safe SFX + ambient synthesizer.
BubbleAudioSynth *bubble_audio_create(double sample_rate, uint32_t seed);

/// Frees all synthesizer resources. Call only after audio rendering has stopped.
void bubble_audio_destroy(BubbleAudioSynth *dsp);

/// Lock-free producer call (main thread). Returns false if the SPSC event ring is full.
bool bubble_audio_enqueue(BubbleAudioSynth *dsp, BubbleSFXKind kind, int32_t param_a, int32_t param_b);

/// Lock-free toggle for the optional whisper-soft world-tuned procedural ambient pad.
void bubble_audio_set_ambient(BubbleAudioSynth *dsp, bool enabled, int32_t world_theme);

/// Lock-free silence query (any thread). Returns true when no events are queued,
/// no voices or fade-outs are active, and the ambient pad gain is effectively silent.
bool whiskers_dsp_is_silent(const WhiskersAudioDSP *dsp);

/// Real-time-safe stereo render callback (audio thread). Zero allocations, zero locks.
void bubble_audio_render(BubbleAudioSynth *dsp, float *left, float *right, int32_t frame_count);

#ifdef __cplusplus
}
#endif

#endif /* WHISKERS_AUDIO_DSP_H */
