#ifndef BUBBLE_AUDIO_DSP_H
#define BUBBLE_AUDIO_DSP_H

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
    BUBBLE_SFX_LOSE = 9
} BubbleSFXKind;

typedef struct BubbleAudioSynth BubbleAudioSynth;

/// Allocates and initializes a preallocated, real-time-safe SFX synthesizer.
BubbleAudioSynth *bubble_audio_create(double sample_rate, uint32_t seed);

/// Frees all synthesizer resources. Call only after audio rendering has stopped.
void bubble_audio_destroy(BubbleAudioSynth *dsp);

/// Lock-free producer call (main thread). Returns false if the SPSC event ring is full.
bool bubble_audio_enqueue(BubbleAudioSynth *dsp, BubbleSFXKind kind, int32_t param_a, int32_t param_b);

/// Real-time-safe stereo render callback (audio thread). Zero allocations, zero locks.
void bubble_audio_render(BubbleAudioSynth *dsp, float *left, float *right, int32_t frame_count);

#ifdef __cplusplus
}
#endif

#endif /* BUBBLE_AUDIO_DSP_H */
