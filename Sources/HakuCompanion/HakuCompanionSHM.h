#ifndef HAKU_COMPANION_SHM_H
#define HAKU_COMPANION_SHM_H

#include <stdint.h>

#define HAKU_SHM_MAGIC   0x48414B55u /* 'HAKU' */
#define HAKU_SHM_VERSION 2u

#define HAKU_FLAG_ENABLE_SPEED  (1u << 0)
#define HAKU_FLAG_ENABLE_AUDIO  (1u << 1)
#define HAKU_FLAG_ENABLE_RENDER (1u << 2)

typedef struct HakuSessionSHM {
    uint32_t magic;                /* 0 */
    uint32_t version;              /* 4 */
    /* Host -> Companion controls */
    float    speedMultiplier;      /* 8: 0.5 ... 5.0 */
    float    volume;               /* 12: 0.0 ... 1.0 */
    uint32_t muted;                /* 16: 0 or 1 */
    uint32_t upscaleMode;          /* 20: 0=off, 1=artworkAndText, 2=retroPixel */
    uint32_t flags;                /* 24: HAKU_FLAG_* */
    float    upscaleScaleFactor;   /* 28: 0 (adaptive), 1.0 (off), 2.0, 3.0, 4.0, 6.0 */
    /* Companion -> Host telemetry */
    uint32_t hookAttached;         /* 32: 1 once attached in target process */
    uint32_t gamePID;              /* 36: active target PID */
    float    measuredFPS;          /* 40: rolling 0.5s FPS using unscaled monotonic clock */
    uint32_t renderWidth;          /* 44 */
    uint32_t renderHeight;         /* 48 */
    uint32_t audioHookActive;      /* 52: 1 once AudioUnit render callback intercepted */
    uint64_t audioCallbackCount;   /* 56 */
    uint64_t frameCount;           /* 64 */
    uint64_t lastFrameTimeNs;      /* 72: real mach_continuous_time in ns */
    uint64_t lastHeartbeatNs;      /* 80: real mach_continuous_time in ns */
    uint32_t activeAudioUnits;     /* 88 */
    uint32_t ksdHookActive;        /* 92: 1 once KUSER_SHARED_DATA shadow page active */
    uint32_t upscaleActiveBackend; /* 96: 0=off, 1=MetalFX, 2=Metal FSR1, 3=Metal Pixel, 4=Passthrough Scaled */
    uint32_t upscaleSrcWidth;      /* 100 */
    uint32_t upscaleSrcHeight;     /* 104 */
    uint32_t upscalePassesApplied; /* 108: total frames presented through HakuMetalPresenter */
    uint32_t upscaleOutWidth;      /* 112 */
    uint32_t upscaleOutHeight;     /* 116 */
    uint32_t windowResizedActive;  /* 120: 1 when user resized game window off native dimensions */
    uint32_t reservedStat0;        /* 124: end of original prefix */
    /* v2: host request and completed presentation are separately sequenced. */
    uint32_t requestRevision;
    uint32_t limitWidth;
    uint32_t reportedRevision;
    uint32_t displayWidth;
    uint32_t displayHeight;
    uint32_t presentationState;
    uint32_t stageCount;
    uint32_t reportSequence;

} HakuSessionSHM;

_Static_assert(sizeof(HakuSessionSHM) == 160, "HakuSessionSHM must be exactly 160 bytes");

#endif /* HAKU_COMPANION_SHM_H */
