#import <AppKit/AppKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AudioUnit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <IOSurface/IOSurface.h>
#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#import <OpenGL/CGLDevice.h>
#import <OpenGL/CGLIOSurface.h>
#import <OpenGL/CGLTypes.h>
#import <OpenGL/OpenGL.h>
#import <OpenGL/gl.h>
#import <OpenGL/glext.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#include <crt_externs.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <limits.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach/mach_vm.h>
#include <mach/semaphore.h>
#include <math.h>
#include <objc/runtime.h>
#include <os/lock.h>
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <sys/select.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#import "HakuCompanionSHM.h"
#import "HakuGeometry.h"

#ifndef GL_READ_BUFFER
#define GL_READ_BUFFER 0x0C02
#endif
#ifndef GL_DRAW_BUFFER
#define GL_DRAW_BUFFER 0x0C01
#endif
#ifndef GL_TEXTURE_RECTANGLE
#define GL_TEXTURE_RECTANGLE 0x84F5
#endif
#ifndef GL_TEXTURE_BINDING_RECTANGLE
#define GL_TEXTURE_BINDING_RECTANGLE 0x84F6
#endif
#ifndef GL_READ_FRAMEBUFFER
#define GL_READ_FRAMEBUFFER 0x8CA8
#endif
#ifndef GL_READ_FRAMEBUFFER_BINDING
#define GL_READ_FRAMEBUFFER_BINDING 0x8CAA
#endif
#ifndef GL_DRAW_FRAMEBUFFER_BINDING
#define GL_DRAW_FRAMEBUFFER_BINDING 0x8CA6
#endif
#ifndef GL_PIXEL_PACK_BUFFER
#define GL_PIXEL_PACK_BUFFER 0x88EB
#endif
#ifndef GL_PIXEL_PACK_BUFFER_BINDING
#define GL_PIXEL_PACK_BUFFER_BINDING 0x88ED
#endif
#ifndef GL_ACTIVE_TEXTURE
#define GL_ACTIVE_TEXTURE 0x84E0
#endif
#ifndef GL_TEXTURE0
#define GL_TEXTURE0 0x84C0
#endif

#define HAKU_MAX_SAFE_OUT_W 5120u
#define HAKU_MAX_SAFE_OUT_H 3200u

#define DYLD_INTERPOSE(_replacement, _replacee) \
    __attribute__((used)) static struct { \
        const void *replacement; \
        const void *replacee; \
    } _interpose_##_replacee __attribute__((section("__DATA,__interpose"))) = { \
        (const void *)(unsigned long)&_replacement, \
        (const void *)(unsigned long)&_replacee \
    };

static HakuSessionSHM *g_shm = NULL;
static double g_machTimebaseNumerOverDenom = 1.0;
static _Atomic bool g_timebaseInitialized = false;

static char g_savedShmPath[PATH_MAX] = {0};
static char g_savedSessionID[128] = {0};
static char g_savedDyldInsert[PATH_MAX * 2] = {0};

static _Atomic bool g_isSkippedHelper = false;
static _Atomic bool g_isAttached = false;
static _Atomic bool g_constructorRan = false;
static _Atomic bool g_metalHookInstalled = false;
static _Atomic bool g_metalCmdBufHookInstalled = false;
static _Atomic bool g_nsglHookInstalled = false;
static _Atomic bool g_wineWindowHooksInstalled = false;
static _Atomic bool g_presenterWatcherStarted = false;
static os_unfair_lock g_attachLock = OS_UNFAIR_LOCK_INIT;
static __thread int g_inGLPresent = 0;

static inline bool haku_render_enabled(void) {
    return g_shm && (__atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED) & HAKU_FLAG_ENABLE_RENDER);
}

static inline uint32_t haku_current_upscale_mode(void) {
    if (!g_shm) return 0;
    uint32_t flags = __atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED);
    if ((flags & HAKU_FLAG_ENABLE_RENDER) == 0) return 0;
    uint32_t m = __atomic_load_n(&g_shm->upscaleMode, __ATOMIC_RELAXED);
    return (m <= 2u) ? m : 1u;
}

static inline float haku_current_upscale_factor(void) {
    if (!g_shm) return 1.0f;
    uint32_t m = haku_current_upscale_mode();
    if (m == 0) return 1.0f;
    float f = 1.0f;
    __atomic_load(&g_shm->upscaleScaleFactor, &f, __ATOMIC_RELAXED);
    // Legacy callers use > 1 as a presenter activation test, not as a target size.
    if (f == 0.0f) return 2.0f;
    if (!isfinite(f) || f <= 1.01f) return 1.0f;
    if (f > 6.0f) return 6.0f;
    return f;
}

static void haku_ensure_timebase(void) {
    if (__builtin_expect(atomic_load_explicit(&g_timebaseInitialized, memory_order_acquire), 1)) return;
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb);
    if (tb.denom != 0) {
        g_machTimebaseNumerOverDenom = (double)tb.numer / (double)tb.denom;
    }
    atomic_store_explicit(&g_timebaseInitialized, true, memory_order_release);
}

static uint64_t haku_real_continuous_ns(void) {
    haku_ensure_timebase();
    uint64_t ticks = mach_continuous_time();
    return (uint64_t)((double)ticks * g_machTimebaseNumerOverDenom);
}

static const char *haku_getenv_from_envp(const char * const *envp, const char *key) {
    if (!key || !*key) return NULL;
    size_t keyLen = strlen(key);
    if (envp) {
        for (const char * const *p = envp; *p != NULL; p++) {
            const char *entry = *p;
            if (strncmp(entry, key, keyLen) == 0 && entry[keyLen] == '=') {
                return entry + keyLen + 1;
            }
        }
    }
    char ***envPtr = _NSGetEnviron();
    if (envPtr && *envPtr) {
        return getenv(key);
    }
    return NULL;
}

static void haku_save_env_string(const char *src, char *dst, size_t cap) {
    if (!src || !*src || !dst || cap == 0) return;
    if (dst[0] != '\0') return;
    snprintf(dst, cap, "%s", src);
}

static void haku_capture_launch_env(const char * const *envp) {
    const char *shm = haku_getenv_from_envp(envp, "HAKU_SESSION_SHM");
    const char *sid = haku_getenv_from_envp(envp, "HAKU_SESSION_ID");
    const char *dyld = haku_getenv_from_envp(envp, "DYLD_INSERT_LIBRARIES");
    haku_save_env_string(shm, g_savedShmPath, sizeof(g_savedShmPath));
    haku_save_env_string(sid, g_savedSessionID, sizeof(g_savedSessionID));
    haku_save_env_string(dyld, g_savedDyldInsert, sizeof(g_savedDyldInsert));
}

static const char *haku_path_basename(const char *s) {
    if (!s) return "";
    const char *base = s;
    for (const char *p = s; *p != '\0'; p++) {
        if (*p == '/' || *p == '\\') {
            base = p + 1;
        }
    }
    return base;
}

static bool haku_token_is_helper_name(const char *rawToken) {
    if (!rawToken || !*rawToken) return false;
    const char *base = haku_path_basename(rawToken);
    if (!*base) return false;

    static const char * const exactHelpers[] = {
        "wineserver", "wineboot", "winecfg", "regedit", "regsvr32",
        "msiexec", "wineconsole", "winedevice", "winemenubuilder",
        "wineboot.exe", "winecfg.exe", "regedit.exe", "regsvr32.exe",
        "msiexec.exe", "wineconsole.exe", "winedevice.exe", "winemenubuilder.exe",
        "services.exe", "rpcss.exe", "plugplay.exe", "svchost.exe",
        "explorer.exe", "start.exe", "conhost.exe", "dxdiag.exe",
        NULL
    };
    for (int i = 0; exactHelpers[i] != NULL; i++) {
        if (strcasecmp(base, exactHelpers[i]) == 0) {
            return true;
        }
    }
    return false;
}

static bool haku_is_helper_process_args(int argc, const char * const *argv) {
    const char *prog = getprogname();
    if (prog && *prog && haku_token_is_helper_name(prog)) {
        return true;
    }

    int effectiveArgc = argc;
    const char * const *effectiveArgv = argv;
    if (!effectiveArgv || effectiveArgc <= 0) {
        int *nsArgc = _NSGetArgc();
        char ***nsArgv = _NSGetArgv();
        if (nsArgc && nsArgv && *nsArgc > 0 && *nsArgv) {
            effectiveArgc = *nsArgc;
            effectiveArgv = (const char * const *)(*nsArgv);
        }
    }

    if (effectiveArgv && effectiveArgc > 0) {
        int checkCount = effectiveArgc < 5 ? effectiveArgc : 5;
        for (int a = 0; a < checkCount; a++) {
            const char *arg = effectiveArgv[a];
            if (!arg || !*arg) continue;
            if (haku_token_is_helper_name(arg)) {
                return true;
            }
        }
    }
    return false;
}

static float haku_current_speed(void) {
    if (!g_shm) return 1.0f;
    uint32_t flags = __atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED);
    if ((flags & HAKU_FLAG_ENABLE_SPEED) == 0) return 1.0f;
    float s = 1.0f;
    __atomic_load(&g_shm->speedMultiplier, &s, __ATOMIC_RELAXED);
    if (!isfinite(s) || s < 0.25f) return 0.25f;
    if (s > 10.0f) return 10.0f;
    return s;
}

static float haku_effective_audio_gain(bool *outMuted) {
    if (!g_shm) {
        if (outMuted) *outMuted = false;
        return 1.0f;
    }
    uint32_t flags = __atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED);
    if ((flags & HAKU_FLAG_ENABLE_AUDIO) == 0) {
        if (outMuted) *outMuted = false;
        return 1.0f;
    }
    uint32_t muted = __atomic_load_n(&g_shm->muted, __ATOMIC_RELAXED);
    float vol = 1.0f;
    __atomic_load(&g_shm->volume, &vol, __ATOMIC_RELAXED);
    if (!isfinite(vol)) vol = 1.0f;
    if (vol < 0.0f) vol = 0.0f;
    if (vol > 1.0f) vol = 1.0f;
    bool isMuted = (muted != 0) || (vol <= 0.0005f);
    if (outMuted) *outMuted = isMuted;
    return isMuted ? 0.0f : vol;
}

static void haku_install_metal_layer_hook(void);
static void haku_install_nsgl_hook(void);
static void haku_install_wine_window_hooks_if_available(void);
static void haku_try_install_ksd_shadow(void);
static void haku_sync_output_unit_volumes_if_needed(bool force);

static void haku_try_attach_shm(int argc, const char * const *argv, const char * const *envp) {
    if (atomic_load_explicit(&g_isAttached, memory_order_acquire)) return;
    if (atomic_load_explicit(&g_isSkippedHelper, memory_order_acquire)) return;

    haku_ensure_timebase();
    os_unfair_lock_lock(&g_attachLock);
    if (atomic_load_explicit(&g_isAttached, memory_order_relaxed) ||
        atomic_load_explicit(&g_isSkippedHelper, memory_order_relaxed)) {
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    haku_capture_launch_env(envp);
    if (g_savedShmPath[0] == '\0') {
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    if (haku_is_helper_process_args(argc, argv)) {
        atomic_store_explicit(&g_isSkippedHelper, true, memory_order_release);
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    int fd = open(g_savedShmPath, O_RDWR);
    if (fd < 0) {
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    struct stat st;
    if (fstat(fd, &st) != 0 || (size_t)st.st_size < sizeof(HakuSessionSHM)) {
        close(fd);
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    void *mapped = mmap(NULL, sizeof(HakuSessionSHM), PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    close(fd);
    if (mapped == MAP_FAILED || !mapped) {
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    HakuSessionSHM *shm = (HakuSessionSHM *)mapped;
    if (shm->magic != HAKU_SHM_MAGIC || shm->version != HAKU_SHM_VERSION) {
        munmap(mapped, sizeof(HakuSessionSHM));
        os_unfair_lock_unlock(&g_attachLock);
        return;
    }

    g_shm = shm;
    __atomic_store_n(&g_shm->hookAttached, 1u, __ATOMIC_RELEASE);
    __atomic_store_n(&g_shm->gamePID, (uint32_t)getpid(), __ATOMIC_RELEASE);
    __atomic_store_n(&g_shm->lastHeartbeatNs, haku_real_continuous_ns(), __ATOMIC_RELAXED);
    atomic_store_explicit(&g_isAttached, true, memory_order_release);
    os_unfair_lock_unlock(&g_attachLock);
}

static inline void haku_ensure_attached_if_needed(void) {
    if (__builtin_expect(atomic_load_explicit(&g_isAttached, memory_order_acquire), 1)) return;
    if (atomic_load_explicit(&g_isSkippedHelper, memory_order_acquire)) return;
    if (!atomic_load_explicit(&g_constructorRan, memory_order_acquire)) {
        const char *prog = getprogname();
        if (!prog || strstr(prog, "preloader") == NULL) {
            return;
        }
    }
    int *argcPtr = _NSGetArgc();
    char ***argvPtr = _NSGetArgv();
    char ***envPtr = _NSGetEnviron();
    if (!argcPtr || *argcPtr <= 0 || !argvPtr || !*argvPtr || !envPtr || !*envPtr) return;
    haku_try_attach_shm(*argcPtr, (const char * const *)(*argvPtr), (const char * const *)(*envPtr));
}

/* ========================================================================= */
/* 0. Propagate Companion Env Across execve (e.g. wine -> start.exe -> Game) */
/* ========================================================================= */

static bool haku_env_contains_key(char *const envp[], const char *keyWithEq) {
    if (!envp || !keyWithEq) return false;
    size_t len = strlen(keyWithEq);
    for (size_t i = 0; envp[i] != NULL; i++) {
        if (strncmp(envp[i], keyWithEq, len) == 0) {
            return true;
        }
    }
    return false;
}

static int haku_execve(const char *path, char *const argv[], char *const envp[]) {
    char ***curEnvPtr = _NSGetEnviron();
    const char * const *fallbackEnv = (curEnvPtr && *curEnvPtr) ? (const char * const *)(*curEnvPtr) : NULL;
    haku_capture_launch_env(envp ? (const char * const *)envp : fallbackEnv);

    if (envp && (g_savedShmPath[0] != '\0' || g_savedDyldInsert[0] != '\0')) {
        bool needShm = (g_savedShmPath[0] != '\0') && !haku_env_contains_key(envp, "HAKU_SESSION_SHM=");
        bool needSid = (g_savedSessionID[0] != '\0') && !haku_env_contains_key(envp, "HAKU_SESSION_ID=");
        bool needDyld = (g_savedDyldInsert[0] != '\0') && !haku_env_contains_key(envp, "DYLD_INSERT_LIBRARIES=");

        if (needShm || needSid || needDyld) {
            size_t count = 0;
            while (envp[count] != NULL) count++;
            char **patched = (char **)calloc(count + 4, sizeof(char *));
            if (patched) {
                for (size_t i = 0; i < count; i++) {
                    patched[i] = envp[i];
                }
                size_t extraIdx = count;
                char *allocStrings[3] = {NULL, NULL, NULL};
                size_t allocCount = 0;

                if (needShm) {
                    size_t len = strlen("HAKU_SESSION_SHM=") + strlen(g_savedShmPath) + 1;
                    char *s = (char *)malloc(len);
                    if (s) {
                        snprintf(s, len, "HAKU_SESSION_SHM=%s", g_savedShmPath);
                        patched[extraIdx++] = s;
                        allocStrings[allocCount++] = s;
                    }
                }
                if (needSid) {
                    size_t len = strlen("HAKU_SESSION_ID=") + strlen(g_savedSessionID) + 1;
                    char *s = (char *)malloc(len);
                    if (s) {
                        snprintf(s, len, "HAKU_SESSION_ID=%s", g_savedSessionID);
                        patched[extraIdx++] = s;
                        allocStrings[allocCount++] = s;
                    }
                }
                if (needDyld) {
                    size_t len = strlen("DYLD_INSERT_LIBRARIES=") + strlen(g_savedDyldInsert) + 1;
                    char *s = (char *)malloc(len);
                    if (s) {
                        snprintf(s, len, "DYLD_INSERT_LIBRARIES=%s", g_savedDyldInsert);
                        patched[extraIdx++] = s;
                        allocStrings[allocCount++] = s;
                    }
                }
                patched[extraIdx] = NULL;

                int rc = execve(path, argv, patched);
                for (size_t i = 0; i < allocCount; i++) {
                    free(allocStrings[i]);
                }
                free(patched);
                return rc;
            }
        }
    }
    return execve(path, argv, envp);
}
DYLD_INTERPOSE(haku_execve, execve);

/* ========================================================================= */
/* 1. Monotonic Virtual Clocks + Wait Scaling (poll / select / sleep)        */
/* ========================================================================= */

typedef struct {
    os_unfair_lock lock;
    int initialized;
    uint64_t realBase;
    uint64_t virtBase;
    double lastSpeed;
} HakuClockDomain;

static HakuClockDomain g_contDomain   = { OS_UNFAIR_LOCK_INIT, 0, 0, 0, 1.0 };
static HakuClockDomain g_absDomain    = { OS_UNFAIR_LOCK_INIT, 0, 0, 0, 1.0 };
static HakuClockDomain g_wallDomain   = { OS_UNFAIR_LOCK_INIT, 0, 0, 0, 1.0 };
static HakuClockDomain g_monoNsDomain = { OS_UNFAIR_LOCK_INIT, 0, 0, 0, 1.0 };

static uint64_t haku_scale_monotonic(HakuClockDomain *dom, uint64_t nowReal, double speed) {
    os_unfair_lock_lock(&dom->lock);
    if (!dom->initialized) {
        dom->initialized = 1;
        dom->realBase = nowReal;
        dom->virtBase = nowReal;
        dom->lastSpeed = speed;
        os_unfair_lock_unlock(&dom->lock);
        return nowReal;
    }

    uint64_t deltaReal = (nowReal >= dom->realBase) ? (nowReal - dom->realBase) : 0ULL;
    double deltaVirtD = (double)deltaReal * dom->lastSpeed;
    uint64_t currentVirt = dom->virtBase + (deltaVirtD >= 0.0 ? (uint64_t)deltaVirtD : 0ULL);

    if (fabs(speed - dom->lastSpeed) > 0.001) {
        dom->realBase = nowReal;
        dom->virtBase = currentVirt;
        dom->lastSpeed = speed;
    }
    os_unfair_lock_unlock(&dom->lock);
    return currentVirt;
}

static uint64_t haku_mach_continuous_time(void) {
    uint64_t nowReal = mach_continuous_time();
    haku_ensure_attached_if_needed();
    if (!g_shm) return nowReal;
    return haku_scale_monotonic(&g_contDomain, nowReal, (double)haku_current_speed());
}
DYLD_INTERPOSE(haku_mach_continuous_time, mach_continuous_time);

static uint64_t haku_mach_absolute_time(void) {
    uint64_t nowReal = mach_absolute_time();
    haku_ensure_attached_if_needed();
    if (!g_shm) return nowReal;
    return haku_scale_monotonic(&g_absDomain, nowReal, (double)haku_current_speed());
}
DYLD_INTERPOSE(haku_mach_absolute_time, mach_absolute_time);

static int haku_gettimeofday(struct timeval * __restrict tp, void * __restrict tzp) {
    int rc = gettimeofday(tp, tzp);
    haku_ensure_attached_if_needed();
    if (rc != 0 || !tp || !g_shm) return rc;
    uint64_t realUs = (uint64_t)tp->tv_sec * 1000000ULL + (uint64_t)tp->tv_usec;
    uint64_t virtUs = haku_scale_monotonic(&g_wallDomain, realUs, (double)haku_current_speed());
    tp->tv_sec = (__darwin_time_t)(virtUs / 1000000ULL);
    tp->tv_usec = (__darwin_suseconds_t)(virtUs % 1000000ULL);
    return rc;
}
DYLD_INTERPOSE(haku_gettimeofday, gettimeofday);

static int haku_clock_gettime(clockid_t clock_id, struct timespec *tp) {
    int rc = clock_gettime(clock_id, tp);
    haku_ensure_attached_if_needed();
    if (rc != 0 || !tp || !g_shm) return rc;

    double speed = (double)haku_current_speed();
    uint64_t realNs = (uint64_t)tp->tv_sec * 1000000000ULL + (uint64_t)tp->tv_nsec;
    uint64_t virtNs = realNs;

    if (clock_id == CLOCK_REALTIME) {
        uint64_t virtUs = haku_scale_monotonic(&g_wallDomain, realNs / 1000ULL, speed);
        virtNs = virtUs * 1000ULL;
    } else if (clock_id == CLOCK_MONOTONIC || clock_id == CLOCK_MONOTONIC_RAW ||
               clock_id == CLOCK_UPTIME_RAW || clock_id == CLOCK_UPTIME_RAW_APPROX ||
               clock_id == CLOCK_MONOTONIC_RAW_APPROX) {
        virtNs = haku_scale_monotonic(&g_monoNsDomain, realNs, speed);
    } else {
        return rc;
    }

    tp->tv_sec = (__darwin_time_t)(virtNs / 1000000000ULL);
    tp->tv_nsec = (long)(virtNs % 1000000000ULL);
    return rc;
}
DYLD_INTERPOSE(haku_clock_gettime, clock_gettime);

static int haku_usleep(useconds_t usec) {
    haku_ensure_attached_if_needed();
    if (!g_shm || usec == 0) return usleep(usec);
    float speed = haku_current_speed();
    if (fabsf(speed - 1.0f) < 0.03f) return usleep(usec);

    double scaled = (double)usec / (double)speed;
    if (scaled < 50.0) scaled = 50.0;
    if (scaled > 5000000.0 && usec <= 1000000) scaled = 2000000.0;
    return usleep((useconds_t)scaled);
}
DYLD_INTERPOSE(haku_usleep, usleep);

static int haku_nanosleep(const struct timespec *rqtp, struct timespec *rmtp) {
    haku_ensure_attached_if_needed();
    if (!g_shm || !rqtp) return nanosleep(rqtp, rmtp);
    float speed = haku_current_speed();
    if (fabsf(speed - 1.0f) < 0.03f) return nanosleep(rqtp, rmtp);

    double totalNs = (double)rqtp->tv_sec * 1e9 + (double)rqtp->tv_nsec;
    if (totalNs <= 0.0) return nanosleep(rqtp, rmtp);

    double scaledNs = totalNs / (double)speed;
    if (scaledNs < 50000.0) scaledNs = 50000.0;
    if (scaledNs > 5e9 && totalNs <= 1e9) scaledNs = 2e9;

    struct timespec adjusted;
    uint64_t adjU64 = (uint64_t)scaledNs;
    adjusted.tv_sec = (__darwin_time_t)(adjU64 / 1000000000ULL);
    adjusted.tv_nsec = (long)(adjU64 % 1000000000ULL);
    return nanosleep(&adjusted, rmtp);
}
DYLD_INTERPOSE(haku_nanosleep, nanosleep);

static int haku_poll(struct pollfd fds[], nfds_t nfds, int timeout) {
    haku_ensure_attached_if_needed();
    if (!g_shm || timeout <= 0) {
        return poll(fds, nfds, timeout);
    }
    haku_try_install_ksd_shadow();
    float speed = haku_current_speed();
    if (fabsf(speed - 1.0f) < 0.03f) {
        return poll(fds, nfds, timeout);
    }
    double scaled = (double)timeout / (double)speed;
    int adjTimeout = (int)llround(scaled);
    if (adjTimeout < 1) adjTimeout = 1;
    if (timeout <= 1000 && adjTimeout > 2000) adjTimeout = 2000;
    return poll(fds, nfds, adjTimeout);
}
DYLD_INTERPOSE(haku_poll, poll);

static int haku_select(int nfds, fd_set * __restrict readfds, fd_set * __restrict writefds,
                       fd_set * __restrict errorfds, struct timeval * __restrict timeout) {
    haku_ensure_attached_if_needed();
    if (!g_shm || !timeout || (timeout->tv_sec <= 0 && timeout->tv_usec <= 0)) {
        return select(nfds, readfds, writefds, errorfds, timeout);
    }
    float speed = haku_current_speed();
    if (fabsf(speed - 1.0f) < 0.03f) {
        return select(nfds, readfds, writefds, errorfds, timeout);
    }
    double totalUs = (double)timeout->tv_sec * 1e6 + (double)timeout->tv_usec;
    if (totalUs <= 0.0) {
        return select(nfds, readfds, writefds, errorfds, timeout);
    }
    double scaledUs = totalUs / (double)speed;
    if (scaledUs < 500.0) scaledUs = 500.0;
    if (totalUs <= 1000000.0 && scaledUs > 2000000.0) scaledUs = 2000000.0;

    struct timeval adjusted;
    uint64_t adjU64 = (uint64_t)scaledUs;
    adjusted.tv_sec = (__darwin_time_t)(adjU64 / 1000000ULL);
    adjusted.tv_usec = (__darwin_suseconds_t)(adjU64 % 1000000ULL);
    return select(nfds, readfds, writefds, errorfds, &adjusted);
}
DYLD_INTERPOSE(haku_select, select);

static kern_return_t haku_semaphore_timedwait(semaphore_t semaphore, mach_timespec_t wait_time) {
    haku_ensure_attached_if_needed();
    if (!g_shm || (wait_time.tv_sec == 0 && wait_time.tv_nsec <= 0)) {
        return semaphore_timedwait(semaphore, wait_time);
    }
    double totalNs = (double)wait_time.tv_sec * 1e9 + (double)wait_time.tv_nsec;
    if (totalNs <= 0.0 || totalNs > 10e9) {
        return semaphore_timedwait(semaphore, wait_time);
    }
    float speed = haku_current_speed();
    if (fabsf(speed - 1.0f) < 0.03f) {
        return semaphore_timedwait(semaphore, wait_time);
    }
    double scaledNs = totalNs / (double)speed;
    double floorNs = (totalNs < 100000.0) ? totalNs : 100000.0;
    if (scaledNs < floorNs) scaledNs = floorNs;
    if (totalNs <= 1e9 && scaledNs > 2e9) scaledNs = 2e9;
    uint64_t adjU64 = (uint64_t)scaledNs;
    mach_timespec_t adjusted;
    adjusted.tv_sec = (unsigned int)(adjU64 / 1000000000ULL);
    adjusted.tv_nsec = (clock_res_t)(adjU64 % 1000000000ULL);
    return semaphore_timedwait(semaphore, adjusted);
}
DYLD_INTERPOSE(haku_semaphore_timedwait, semaphore_timedwait);

/* ========================================================================= */
/* 1b. Per-Process KUSER_SHARED_DATA (0x7ffe0000) Shadowing for Wine         */
/* ========================================================================= */

#if defined(__x86_64__)
typedef struct {
    volatile uint32_t LowPart;
    volatile int32_t  High1Time;
    volatile int32_t  High2Time;
} HakuKSystemTime;

static uint64_t haku_read_ksystem_time(const volatile uint8_t *base, size_t offset) {
    const volatile HakuKSystemTime *kt = (const volatile HakuKSystemTime *)(base + offset);
    for (int i = 0; i < 64; i++) {
        int32_t h1 = kt->High1Time;
        __c11_atomic_thread_fence(__ATOMIC_ACQUIRE);
        uint32_t lo = kt->LowPart;
        __c11_atomic_thread_fence(__ATOMIC_ACQUIRE);
        int32_t h2 = kt->High2Time;
        if (h1 == h2) {
            return (((uint64_t)(uint32_t)h1) << 32) | (uint64_t)lo;
        }
    }
    return (((uint64_t)(uint32_t)kt->High1Time) << 32) | (uint64_t)kt->LowPart;
}

static void haku_write_ksystem_time(volatile uint8_t *base, size_t offset, uint64_t value) {
    volatile HakuKSystemTime *kt = (volatile HakuKSystemTime *)(base + offset);
    int32_t hi = (int32_t)(value >> 32);
    uint32_t lo = (uint32_t)(value & 0xFFFFFFFFULL);
    kt->High2Time = hi;
    __c11_atomic_thread_fence(__ATOMIC_SEQ_CST);
    kt->LowPart = lo;
    __c11_atomic_thread_fence(__ATOMIC_SEQ_CST);
    kt->High1Time = hi;
}

static _Atomic int g_ksdInstallState = 0; /* 0=idle, 1=installing/active, 2=failed_permanently */
static _Atomic int g_ksdAttempts = 0;
static uint8_t *g_ksdPage = NULL;
static uint64_t g_ksdInitRealNs = 0;
static uint64_t g_ksdBaseInterrupt100ns = 0;
static uint64_t g_ksdBaseSystem100ns = 0;
static uint64_t g_ksdBaseTickMs = 0;

static void *haku_ksd_ticker_main(void *unused) {
    (void)unused;
    uint64_t prevRealNs = g_ksdInitRealNs;
    double accumInterrupt100ns = (double)g_ksdBaseInterrupt100ns;
    double accumSystem100ns = (double)g_ksdBaseSystem100ns;
    double accumTickMs = (double)g_ksdBaseTickMs;

    for (;;) {
        usleep(1000);
        if (!g_shm || !g_ksdPage) continue;

        uint64_t nowNs = haku_real_continuous_ns();
        uint64_t deltaNs = (nowNs >= prevRealNs) ? (nowNs - prevRealNs) : 0ULL;
        prevRealNs = nowNs;

        if (deltaNs > 0 && deltaNs < 5000000000ULL) {
            double speed = (double)haku_current_speed();
            double scaledNs = (double)deltaNs * speed;
            double delta100ns = scaledNs / 100.0;
            double deltaMs = scaledNs / 1000000.0;

            accumInterrupt100ns += delta100ns;
            accumSystem100ns += delta100ns;
            accumTickMs += deltaMs;

            uint64_t intrU64 = (uint64_t)accumInterrupt100ns;
            uint64_t sysU64  = (uint64_t)accumSystem100ns;
            uint64_t tickU64 = (uint64_t)accumTickMs;

            haku_write_ksystem_time(g_ksdPage, 0x008, intrU64);
            haku_write_ksystem_time(g_ksdPage, 0x014, sysU64);
            haku_write_ksystem_time(g_ksdPage, 0x320, tickU64);
            *(volatile uint32_t *)(g_ksdPage + 0x000) = (uint32_t)(tickU64 & 0xFFFFFFFFULL);
        }

        haku_sync_output_unit_volumes_if_needed(false);
    }
    return NULL;
}

static void haku_try_install_ksd_shadow(void) {
    if (!g_shm) return;
    int expected = 0;
    if (!atomic_compare_exchange_strong(&g_ksdInstallState, &expected, 1)) {
        return;
    }

    int attempts = atomic_fetch_add(&g_ksdAttempts, 1);
    if (attempts >= 32) {
        atomic_store(&g_ksdInstallState, 2);
        return;
    }

    mach_vm_address_t addr = 0x7ffe0000ULL;
    mach_vm_size_t size = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t obj = MACH_PORT_NULL;

    kern_return_t kr = mach_vm_region(
        mach_task_self(),
        &addr,
        &size,
        VM_REGION_BASIC_INFO_64,
        (vm_region_info_t)&info,
        &count,
        &obj
    );
    if (obj != MACH_PORT_NULL) {
        mach_port_deallocate(mach_task_self(), obj);
    }

    if (kr != KERN_SUCCESS || addr != 0x7ffe0000ULL || size < 4096 || (info.protection & VM_PROT_READ) == 0) {
        atomic_store(&g_ksdInstallState, 0);
        return;
    }

    const uint8_t *src = (const uint8_t *)(uintptr_t)0x7ffe0000ULL;
    uint32_t majorVer = *(const uint32_t *)(src + 0x26c);
    if (majorVer < 4 || majorVer > 15) {
        atomic_store(&g_ksdInstallState, 0);
        return;
    }

    uint8_t backup[4096];
    memcpy(backup, src, sizeof(backup));

    void *remapped = mmap(
        (void *)(uintptr_t)0x7ffe0000ULL,
        4096,
        PROT_READ | PROT_WRITE,
        MAP_FIXED | MAP_PRIVATE | MAP_ANON,
        -1,
        0
    );
    if (remapped == MAP_FAILED || (uintptr_t)remapped != 0x7ffe0000ULL) {
        atomic_store(&g_ksdInstallState, 2);
        return;
    }

    memcpy(remapped, backup, sizeof(backup));
    g_ksdPage = (uint8_t *)remapped;
    g_ksdInitRealNs = haku_real_continuous_ns();
    g_ksdBaseInterrupt100ns = haku_read_ksystem_time(g_ksdPage, 0x008);
    g_ksdBaseSystem100ns    = haku_read_ksystem_time(g_ksdPage, 0x014);
    g_ksdBaseTickMs         = haku_read_ksystem_time(g_ksdPage, 0x320);

    pthread_t th;
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);
    int prc = pthread_create(&th, &attr, haku_ksd_ticker_main, NULL);
    pthread_attr_destroy(&attr);
    if (prc == 0) {
        __atomic_store_n(&g_shm->ksdHookActive, 1u, __ATOMIC_RELEASE);
    } else {
        atomic_store(&g_ksdInstallState, 2);
    }
}
#else
static void haku_try_install_ksd_shadow(void) {}
#endif

/* ========================================================================= */
/* 2. Per-Game CoreAudio Render Callback + HAL Volume + AUGraph Interposition*/
/* ========================================================================= */

#define HAKU_MAX_AUDIO_SLOTS 64

typedef struct {
    AudioUnit unit;
    AURenderCallback origProc;
    void *origRefCon;
    AudioStreamBasicDescription asbd;
    bool hasASBD;
    bool active;
} HakuAudioSlot;

typedef struct {
    AudioUnit unit;
    Float32 appRequestedVolume;
    bool hasAppVolume;
    bool active;
} HakuOutputUnitSlot;

static HakuAudioSlot g_audioSlots[HAKU_MAX_AUDIO_SLOTS];
static HakuOutputUnitSlot g_outputUnits[HAKU_MAX_AUDIO_SLOTS];
static os_unfair_lock g_audioLock = OS_UNFAIR_LOCK_INIT;
static float g_lastSyncedAudioGain = -1.0f;

static void haku_register_output_unit_locked(AudioUnit unit, Float32 *requestedVol) {
    if (!unit) return;
    HakuOutputUnitSlot *freeSlot = NULL;
    for (int i = 0; i < HAKU_MAX_AUDIO_SLOTS; i++) {
        if (g_outputUnits[i].active && g_outputUnits[i].unit == unit) {
            if (requestedVol) {
                g_outputUnits[i].appRequestedVolume = *requestedVol;
                g_outputUnits[i].hasAppVolume = true;
            }
            return;
        }
        if (!g_outputUnits[i].active && !freeSlot) {
            freeSlot = &g_outputUnits[i];
        }
    }
    if (freeSlot) {
        memset(freeSlot, 0, sizeof(*freeSlot));
        freeSlot->unit = unit;
        freeSlot->appRequestedVolume = requestedVol ? *requestedVol : 1.0f;
        freeSlot->hasAppVolume = (requestedVol != NULL);
        freeSlot->active = true;
    }
}

static void haku_sync_output_unit_volumes_if_needed(bool force) {
    if (!g_shm) return;
    float gain = haku_effective_audio_gain(NULL);
    if (!force && fabsf(gain - g_lastSyncedAudioGain) < 0.002f) {
        return;
    }
    g_lastSyncedAudioGain = gain;

    AudioUnit units[HAKU_MAX_AUDIO_SLOTS];
    Float32 vols[HAKU_MAX_AUDIO_SLOTS];
    int count = 0;

    os_unfair_lock_lock(&g_audioLock);
    for (int i = 0; i < HAKU_MAX_AUDIO_SLOTS; i++) {
        if (!g_outputUnits[i].active || !g_outputUnits[i].unit) continue;
        bool hasRenderCB = false;
        for (int j = 0; j < HAKU_MAX_AUDIO_SLOTS; j++) {
            if (g_audioSlots[j].active && g_audioSlots[j].unit == g_outputUnits[i].unit) {
                hasRenderCB = true;
                break;
            }
        }
        if (!hasRenderCB) {
            units[count] = g_outputUnits[i].unit;
            Float32 baseVol = g_outputUnits[i].hasAppVolume ? g_outputUnits[i].appRequestedVolume : 1.0f;
            vols[count] = baseVol * gain;
            count++;
        }
    }
    os_unfair_lock_unlock(&g_audioLock);

    for (int i = 0; i < count; i++) {
        AudioUnitSetParameter(units[i], kHALOutputParam_Volume, kAudioUnitScope_Global, 0, vols[i], 0);
    }
}

static OSStatus haku_audio_render_trampoline(
    void *inRefCon,
    AudioUnitRenderActionFlags *ioActionFlags,
    const AudioTimeStamp *inTimeStamp,
    UInt32 inBusNumber,
    UInt32 inNumberFrames,
    AudioBufferList *ioData
) {
    HakuAudioSlot *slot = (HakuAudioSlot *)inRefCon;
    AURenderCallback origProc = NULL;
    void *origRefCon = NULL;
    AudioUnit unit = NULL;
    AudioStreamBasicDescription asbd;
    memset(&asbd, 0, sizeof(asbd));
    bool hasASBD = false;

    /* Lock-free fast path for real-time CoreAudio I/O thread: never block on g_audioLock. */
    if (slot && __atomic_load_n(&slot->active, __ATOMIC_ACQUIRE)) {
        origProc = __atomic_load_n(&slot->origProc, __ATOMIC_RELAXED);
        origRefCon = __atomic_load_n(&slot->origRefCon, __ATOMIC_RELAXED);
        unit = __atomic_load_n(&slot->unit, __ATOMIC_RELAXED);
        if (__atomic_load_n(&slot->hasASBD, __ATOMIC_ACQUIRE)) {
            asbd = slot->asbd;
            hasASBD = true;
        }
    }

    if (!origProc) {
        if (ioData) {
            for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
                if (ioData->mBuffers[b].mData && ioData->mBuffers[b].mDataByteSize > 0) {
                    memset(ioData->mBuffers[b].mData, 0, ioData->mBuffers[b].mDataByteSize);
                }
            }
        }
        return noErr;
    }

    OSStatus err = origProc(origRefCon, ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames, ioData);
    if (err != noErr || !ioData || !g_shm) {
        return err;
    }

    if (!hasASBD && unit != NULL && !__atomic_load_n(&slot->hasASBD, __ATOMIC_ACQUIRE)) {
        UInt32 sz = sizeof(asbd);
        AudioStreamBasicDescription fetched;
        memset(&fetched, 0, sizeof(fetched));
        if (AudioUnitGetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, inBusNumber, &fetched, &sz) == noErr) {
            if (os_unfair_lock_trylock(&g_audioLock)) {
                if (slot->active && slot->unit == unit && !slot->hasASBD) {
                    slot->asbd = fetched;
                    __atomic_store_n(&slot->hasASBD, true, __ATOMIC_RELEASE);
                }
                os_unfair_lock_unlock(&g_audioLock);
            }
            asbd = fetched;
            hasASBD = true;
        }
    }

    __atomic_fetch_add(&g_shm->audioCallbackCount, 1ULL, __ATOMIC_RELAXED);
    __atomic_store_n(&g_shm->audioHookActive, 1u, __ATOMIC_RELAXED);

    bool isMuted = false;
    float gain = haku_effective_audio_gain(&isMuted);

    if (isMuted) {
        for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
            AudioBuffer *buf = &ioData->mBuffers[b];
            if (buf->mData && buf->mDataByteSize > 0) {
                memset(buf->mData, 0, buf->mDataByteSize);
            }
        }
        if (ioActionFlags) {
            *ioActionFlags |= kAudioUnitRenderAction_OutputIsSilence;
        }
    } else if (gain < 0.9995f) {
        bool isFloat32 = !hasASBD || ((asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0 && asbd.mBitsPerChannel == 32);
        bool isInt16 = hasASBD && ((asbd.mFormatFlags & kAudioFormatFlagIsSignedInteger) != 0 && asbd.mBitsPerChannel == 16);
        bool isInt32 = hasASBD && ((asbd.mFormatFlags & kAudioFormatFlagIsSignedInteger) != 0 && asbd.mBitsPerChannel == 32);

        for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
            AudioBuffer *buf = &ioData->mBuffers[b];
            if (!buf->mData || buf->mDataByteSize == 0) continue;

            if (isFloat32) {
                float *samples = (float *)buf->mData;
                UInt32 count = buf->mDataByteSize / sizeof(float);
                for (UInt32 i = 0; i < count; i++) {
                    samples[i] *= gain;
                }
            } else if (isInt16) {
                int16_t *samples = (int16_t *)buf->mData;
                UInt32 count = buf->mDataByteSize / sizeof(int16_t);
                for (UInt32 i = 0; i < count; i++) {
                    samples[i] = (int16_t)((float)samples[i] * gain);
                }
            } else if (isInt32) {
                int32_t *samples = (int32_t *)buf->mData;
                UInt32 count = buf->mDataByteSize / sizeof(int32_t);
                for (UInt32 i = 0; i < count; i++) {
                    samples[i] = (int32_t)((double)samples[i] * (double)gain);
                }
            }
        }
    }

    return err;
}

static HakuAudioSlot *haku_find_or_alloc_audio_slot_locked(AudioUnit unit, bool allocateIfMissing) {
    HakuAudioSlot *freeSlot = NULL;
    for (int i = 0; i < HAKU_MAX_AUDIO_SLOTS; i++) {
        if (g_audioSlots[i].active && g_audioSlots[i].unit == unit) {
            return &g_audioSlots[i];
        }
        if (!g_audioSlots[i].active && !freeSlot) {
            freeSlot = &g_audioSlots[i];
        }
    }
    if (allocateIfMissing && freeSlot) {
        memset(freeSlot, 0, sizeof(*freeSlot));
        __atomic_store_n(&freeSlot->unit, unit, __ATOMIC_RELAXED);
        __atomic_store_n(&freeSlot->active, true, __ATOMIC_RELEASE);
        return freeSlot;
    }
    return NULL;
}

static OSStatus haku_AudioUnitSetProperty(
    AudioUnit inUnit,
    AudioUnitPropertyID inID,
    AudioUnitScope inScope,
    AudioUnitElement inElement,
    const void *inData,
    UInt32 inDataSize
) {
    haku_ensure_attached_if_needed();
    if (g_shm && inUnit && inData) {
        if (inID == kAudioUnitProperty_SetRenderCallback && inDataSize >= sizeof(AURenderCallbackStruct)) {
            const AURenderCallbackStruct *cb = (const AURenderCallbackStruct *)inData;
            if (cb->inputProc && cb->inputProc != haku_audio_render_trampoline) {
                os_unfair_lock_lock(&g_audioLock);
                HakuAudioSlot *slot = haku_find_or_alloc_audio_slot_locked(inUnit, true);
                if (slot) {
                    __atomic_store_n(&slot->origProc, cb->inputProc, __ATOMIC_RELAXED);
                    __atomic_store_n(&slot->origRefCon, cb->inputProcRefCon, __ATOMIC_RELAXED);
                    __atomic_store_n(&slot->active, true, __ATOMIC_RELEASE);
                    uint32_t count = 0;
                    for (int i = 0; i < HAKU_MAX_AUDIO_SLOTS; i++) {
                        if (g_audioSlots[i].active) count++;
                    }
                    __atomic_store_n(&g_shm->activeAudioUnits, count, __ATOMIC_RELAXED);
                }
                os_unfair_lock_unlock(&g_audioLock);

                if (slot) {
                    AURenderCallbackStruct wrapped;
                    wrapped.inputProc = haku_audio_render_trampoline;
                    wrapped.inputProcRefCon = slot;
                    __atomic_store_n(&g_shm->audioHookActive, 1u, __ATOMIC_RELAXED);
                    return AudioUnitSetProperty(inUnit, inID, inScope, inElement, &wrapped, sizeof(wrapped));
                }
            }
        } else if (inID == kAudioUnitProperty_StreamFormat && inDataSize >= sizeof(AudioStreamBasicDescription)) {
            const AudioStreamBasicDescription *fmt = (const AudioStreamBasicDescription *)inData;
            os_unfair_lock_lock(&g_audioLock);
            HakuAudioSlot *slot = haku_find_or_alloc_audio_slot_locked(inUnit, false);
            if (slot) {
                slot->asbd = *fmt;
                __atomic_store_n(&slot->hasASBD, true, __ATOMIC_RELEASE);
            }
            os_unfair_lock_unlock(&g_audioLock);
        }
    }
    return AudioUnitSetProperty(inUnit, inID, inScope, inElement, inData, inDataSize);
}
DYLD_INTERPOSE(haku_AudioUnitSetProperty, AudioUnitSetProperty);

static OSStatus haku_AudioUnitSetParameter(
    AudioUnit inUnit,
    AudioUnitParameterID inID,
    AudioUnitScope inScope,
    AudioUnitElement inElement,
    AudioUnitParameterValue inValue,
    UInt32 inBufferOffsetInFrames
) {
    haku_ensure_attached_if_needed();
    if (g_shm && inUnit && inID == kHALOutputParam_Volume) {
        os_unfair_lock_lock(&g_audioLock);
        Float32 req = inValue;
        haku_register_output_unit_locked(inUnit, &req);
        bool hasRenderCB = (haku_find_or_alloc_audio_slot_locked(inUnit, false) != NULL);
        os_unfair_lock_unlock(&g_audioLock);

        __atomic_store_n(&g_shm->audioHookActive, 1u, __ATOMIC_RELAXED);
        if (!hasRenderCB) {
            float gain = haku_effective_audio_gain(NULL);
            return AudioUnitSetParameter(inUnit, inID, inScope, inElement, req * gain, inBufferOffsetInFrames);
        }
    }
    return AudioUnitSetParameter(inUnit, inID, inScope, inElement, inValue, inBufferOffsetInFrames);
}
DYLD_INTERPOSE(haku_AudioUnitSetParameter, AudioUnitSetParameter);

static OSStatus haku_AudioOutputUnitStart(AudioUnit ci) {
    haku_ensure_attached_if_needed();
    if (g_shm && ci) {
        __atomic_store_n(&g_shm->audioHookActive, 1u, __ATOMIC_RELAXED);
        bool hasRenderSlot = false;
        Float32 reqVol = 1.0f;
        os_unfair_lock_lock(&g_audioLock);
        haku_register_output_unit_locked(ci, NULL);
        hasRenderSlot = (haku_find_or_alloc_audio_slot_locked(ci, false) != NULL);
        for (int i = 0; i < HAKU_MAX_AUDIO_SLOTS; i++) {
            if (g_outputUnits[i].active && g_outputUnits[i].unit == ci && g_outputUnits[i].hasAppVolume) {
                reqVol = g_outputUnits[i].appRequestedVolume;
                break;
            }
        }
        os_unfair_lock_unlock(&g_audioLock);
        if (!hasRenderSlot) {
            float gain = haku_effective_audio_gain(NULL);
            AudioUnitSetParameter(ci, kHALOutputParam_Volume, kAudioUnitScope_Global, 0, reqVol * gain, 0);
        }
    }
    return AudioOutputUnitStart(ci);
}
DYLD_INTERPOSE(haku_AudioOutputUnitStart, AudioOutputUnitStart);

static OSStatus haku_AUGraphStart(AUGraph inGraph) {
    OSStatus rc = AUGraphStart(inGraph);
    haku_ensure_attached_if_needed();
    if (rc == noErr && g_shm && inGraph) {
        UInt32 nodeCount = 0;
        if (AUGraphGetNodeCount(inGraph, &nodeCount) == noErr) {
            os_unfair_lock_lock(&g_audioLock);
            for (UInt32 i = 0; i < nodeCount; i++) {
                AUNode node = 0;
                if (AUGraphGetIndNode(inGraph, i, &node) == noErr) {
                    AudioUnit unit = NULL;
                    if (AUGraphNodeInfo(inGraph, node, NULL, &unit) == noErr && unit != NULL) {
                        haku_register_output_unit_locked(unit, NULL);
                    }
                }
            }
            os_unfair_lock_unlock(&g_audioLock);
            __atomic_store_n(&g_shm->audioHookActive, 1u, __ATOMIC_RELAXED);
            haku_sync_output_unit_volumes_if_needed(true);
        }
    }
    return rc;
}
DYLD_INTERPOSE(haku_AUGraphStart, AUGraphStart);

/* ========================================================================= */
/* 3. HakuMetalPresenter: Single-Window MetalFX / FSR 1.0 / Sharp-Bilinear   */
/* ========================================================================= */

typedef struct {
    float scaleX;
    float scaleY;
    float flipY;
    float reconstruction;
    float texSizeX;
    float texSizeY;
} HakuMetalUniforms;

static NSString *const kHakuMetalShaderSource =
@"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct VOut { float4 pos [[position]]; float2 uv; };\n"
"struct Params {\n"
"  float2 scale;\n"
"  float flipY;\n"
"  float reconstruction;\n"
"  float2 texSize;\n"
"};\n"
"vertex VOut hakuVS(uint vid [[vertex_id]], constant Params& u [[buffer(0)]]) {\n"
"  const float2 p[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };\n"
"  const float2 uvGL[3] = { float2(0.0, 0.0), float2(2.0, 0.0), float2(0.0, 2.0) };\n"
"  const float2 uvTop[3] = { float2(0.0, 1.0), float2(2.0, 1.0), float2(0.0, -1.0) };\n"
"  VOut o;\n"
"  o.pos = float4(p[vid] * u.scale, 0.0, 1.0);\n"
"  o.uv = (u.flipY > 0.5) ? uvGL[vid] : uvTop[vid];\n"
"  return o;\n"
"}\n"
"fragment float4 hakuPassthrough(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]]) {\n"
"  constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);\n"
"  if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) return float4(0.0, 0.0, 0.0, 1.0);\n"
"  return float4(tex.sample(s, in.uv).rgb, 1.0);\n"
"}\n"
"fragment float4 hakuReconstruct(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]], constant Params& u [[buffer(0)]]) {\n"
"  constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);\n"
"  if (any(in.uv < 0.0) || any(in.uv > 1.0)) return float4(0.0,0.0,0.0,1.0);\n"
"  float2 t = in.uv * u.texSize - 0.5;\n"
"  float2 f = fract(t);\n"
"  float2 offset = (smoothstep(0.0, 1.0, f) - f) * u.reconstruction;\n"
"  return float4(tex.sample(s, in.uv + offset / u.texSize).rgb, 1.0);\n"
"}\n"
"fragment float4 hakuSharpBilinear(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]], constant Params& u [[buffer(0)]]) {\n"
"  constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);\n"
"  if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) return float4(0.0, 0.0, 0.0, 1.0);\n"
"  float2 srcSz = max(u.texSize, float2(1.0));\n"
"  float2 pix = in.uv * srcSz;\n"
"  float2 p = pix - 0.5;\n"
"  float2 base = floor(p);\n"
"  float2 frac = p - base;\n"
"  float2 fw = max(fwidth(pix), float2(1e-4));\n"
"  float2 sf = clamp((frac - 0.5) / fw + 0.5, 0.0, 1.0);\n"
"  return float4(tex.sample(s, (base + 0.5 + sf) / srcSz).rgb, 1.0);\n"
"}\n"
"static inline float hakuLuma(float3 c) { return c.g * 0.5 + (c.r + c.b) * 0.25; }\n"
"static inline void hakuEasuSet(thread float2& dir, thread float& len, float2 pp, bool bS, bool bT, bool bU, bool bV, float lA, float lB, float lC, float lD, float lE) {\n"
"  float w = 0.0;\n"
"  if (bS) w = (1.0 - pp.x) * (1.0 - pp.y);\n"
"  if (bT) w =        pp.x  * (1.0 - pp.y);\n"
"  if (bU) w = (1.0 - pp.x) *        pp.y;\n"
"  if (bV) w =        pp.x  *        pp.y;\n"
"  float dc = lD - lC, cb = lC - lB;\n"
"  float lenX = max(abs(dc), abs(cb)); lenX = (lenX > 1e-5) ? (1.0 / lenX) : 0.0;\n"
"  float dirX = lD - lB; dir.x += dirX * w; lenX = clamp(abs(dirX) * lenX, 0.0, 1.0); len += lenX * lenX * w;\n"
"  float ec = lE - lC, ca = lC - lA;\n"
"  float lenY = max(abs(ec), abs(ca)); lenY = (lenY > 1e-5) ? (1.0 / lenY) : 0.0;\n"
"  float dirY = lE - lA; dir.y += dirY * w; lenY = clamp(abs(dirY) * lenY, 0.0, 1.0); len += lenY * lenY * w;\n"
"}\n"
"static inline void hakuEasuTap(thread float3& aC, thread float& aW, float2 off, float2 dir, float2 len, float lob, float clp, float3 c) {\n"
"  float2 v; v.x = (off.x * dir.x) + (off.y * dir.y); v.y = (off.x * (-dir.y)) + (off.y * dir.x);\n"
"  v *= len; float d2 = min(dot(v, v), clp);\n"
"  float wB = (2.0 / 5.0) * d2 - 1.0; float wA = lob * d2 - 1.0;\n"
"  wB *= wB; wA *= wA; wB = (25.0 / 16.0) * wB - (25.0 / 16.0 - 1.0);\n"
"  float w = wB * wA; aC += c * w; aW += w;\n"
"}\n"
"static inline float3 hakuTap(texture2d<float> tex, sampler s, float2 fp, float2 invSrc, float dx, float dy) {\n"
"  return tex.sample(s, (fp + float2(dx + 0.5, dy + 0.5)) * invSrc).rgb;\n"
"}\n"
"fragment float4 hakuFSR1EASU(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]], constant Params& u [[buffer(0)]]) {\n"
"  constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);\n"
"  if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) return float4(0.0, 0.0, 0.0, 1.0);\n"
"  float2 srcSz = max(u.texSize, float2(1.0));\n"
"  float2 invSrc = 1.0 / srcSz;\n"
"  float2 pp = in.uv * srcSz - 0.5;\n"
"  float2 fp = floor(pp);\n"
"  pp -= fp;\n"
"  float3 b = hakuTap(tex,s,fp,invSrc,0.0,-1.0), c = hakuTap(tex,s,fp,invSrc,1.0,-1.0), e = hakuTap(tex,s,fp,invSrc,-1.0,0.0), f = hakuTap(tex,s,fp,invSrc,0.0,0.0), g = hakuTap(tex,s,fp,invSrc,1.0,0.0), h = hakuTap(tex,s,fp,invSrc,2.0,0.0);\n"
"  float3 i = hakuTap(tex,s,fp,invSrc,-1.0,1.0), j = hakuTap(tex,s,fp,invSrc,0.0,1.0), k = hakuTap(tex,s,fp,invSrc,1.0,1.0), l = hakuTap(tex,s,fp,invSrc,2.0,1.0), n = hakuTap(tex,s,fp,invSrc,0.0,2.0), o = hakuTap(tex,s,fp,invSrc,1.0,2.0);\n"
"  float lb=hakuLuma(b),lc=hakuLuma(c),le=hakuLuma(e),lf=hakuLuma(f),lg=hakuLuma(g),lh=hakuLuma(h);\n"
"  float li=hakuLuma(i),lj=hakuLuma(j),lk=hakuLuma(k),ll=hakuLuma(l),ln=hakuLuma(n),lo=hakuLuma(o);\n"
"  float2 dir = float2(0.0); float len = 0.0;\n"
"  hakuEasuSet(dir,len,pp,true,false,false,false,lb,le,lf,lg,lj);\n"
"  hakuEasuSet(dir,len,pp,false,true,false,false,lc,lf,lg,lh,lk);\n"
"  hakuEasuSet(dir,len,pp,false,false,true,false,lf,li,lj,lk,ln);\n"
"  hakuEasuSet(dir,len,pp,false,false,false,true,lg,lj,lk,ll,lo);\n"
"  float dirR = dot(dir, dir);\n"
"  dir = (dirR < 1e-5) ? float2(1.0, 0.0) : dir * rsqrt(dirR);\n"
"  len = len * 0.5; len *= len;\n"
"  float stretch = 1.0 / max(abs(dir.x), abs(dir.y));\n"
"  float2 len2 = float2(1.0 + (stretch - 1.0) * len, 1.0 - 0.5 * len);\n"
"  float lob = 0.5 + ((1.0 / 4.0 - 0.04) - 0.5) * len;\n"
"  float clp = 1.0 / lob;\n"
"  float3 aC = float3(0.0); float aW = 0.0;\n"
"  hakuEasuTap(aC,aW,float2(0.0,-1.0)-pp,dir,len2,lob,clp,b);\n"
"  hakuEasuTap(aC,aW,float2(1.0,-1.0)-pp,dir,len2,lob,clp,c);\n"
"  hakuEasuTap(aC,aW,float2(-1.0,0.0)-pp,dir,len2,lob,clp,e);\n"
"  hakuEasuTap(aC,aW,float2(0.0,0.0)-pp,dir,len2,lob,clp,f);\n"
"  hakuEasuTap(aC,aW,float2(1.0,0.0)-pp,dir,len2,lob,clp,g);\n"
"  hakuEasuTap(aC,aW,float2(2.0,0.0)-pp,dir,len2,lob,clp,h);\n"
"  hakuEasuTap(aC,aW,float2(-1.0,1.0)-pp,dir,len2,lob,clp,i);\n"
"  hakuEasuTap(aC,aW,float2(0.0,1.0)-pp,dir,len2,lob,clp,j);\n"
"  hakuEasuTap(aC,aW,float2(1.0,1.0)-pp,dir,len2,lob,clp,k);\n"
"  hakuEasuTap(aC,aW,float2(2.0,1.0)-pp,dir,len2,lob,clp,l);\n"
"  hakuEasuTap(aC,aW,float2(0.0,2.0)-pp,dir,len2,lob,clp,n);\n"
"  hakuEasuTap(aC,aW,float2(1.0,2.0)-pp,dir,len2,lob,clp,o);\n"
"  float3 min4 = min(min(f,g),min(j,k)), max4 = max(max(f,g),max(j,k));\n"
"  return float4(saturate(clamp(aC / max(aW, 1e-4), min4, max4)), 1.0);\n"
"}\n";

static bool haku_render_debug(void) {
    static dispatch_once_t once;
    static bool enabled;
    dispatch_once(&once, ^{ enabled = getenv("HAKU_RENDER_DEBUG") != NULL; });
    return enabled;
}

static void haku_compute_safe_upscale_size(uint32_t srcW, uint32_t srcH, float factor, uint32_t *outW, uint32_t *outH) {
    if (factor <= 1.01f) {
        *outW = srcW;
        *outH = srcH;
        return;
    }
    double desiredW = (double)srcW * (double)factor;
    double desiredH = (double)srcH * (double)factor;
    double cap = fmin(1.0, fmin((double)HAKU_MAX_SAFE_OUT_W / desiredW, (double)HAKU_MAX_SAFE_OUT_H / desiredH));
    uint32_t w = (uint32_t)llround(desiredW * cap);
    uint32_t h = (uint32_t)llround(desiredH * cap);
    w = (w / 2u) * 2u;
    h = (h / 2u) * 2u;
    if (w < srcW) w = srcW;
    if (h < srcH) h = srcH;
    if (w > HAKU_MAX_SAFE_OUT_W) w = HAKU_MAX_SAFE_OUT_W;
    if (h > HAKU_MAX_SAFE_OUT_H) h = HAKU_MAX_SAFE_OUT_H;
    *outW = w;
    *outH = h;
}

typedef struct {
    bool initialized;
    bool failed;
    bool supportsMetalFX;
    id<MTLDevice> device;
    id<MTLCommandQueue> queue;
    id<MTLRenderPipelineState> psoPass;
    id<MTLRenderPipelineState> psoPixel;
    id<MTLRenderPipelineState> psoReconstruct;
    id<MTLRenderPipelineState> psoFSR1;
    id<MTLTexture> privateInTex;
    NSUInteger inW, inH;
    id<MTLFXSpatialScaler> primaryScaler;
    id<MTLTexture> primaryOutTex;
    NSUInteger pInW, pInH, pOutW, pOutH;
    id<MTLFXSpatialScaler> cascadeScaler;
    id<MTLTexture> cascadeOutTex;
    NSUInteger cInW, cInH, cOutW, cOutH;
    id<MTLTexture> easuOutTex;
    NSUInteger eW, eH;
} HakuMetalPipelineCache;

static HakuMetalPipelineCache g_mfxCache = {0};
static os_unfair_lock g_mfxCacheLock = OS_UNFAIR_LOCK_INIT;

static id<MTLRenderPipelineState> haku_build_mtl_pso(id<MTLDevice> dev, id<MTLLibrary> lib, NSString *vsName, NSString *fsName) {
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:vsName];
    d.fragmentFunction = [lib newFunctionWithName:fsName];
    d.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    NSError *err = nil;
    return [dev newRenderPipelineStateWithDescriptor:d error:&err];
}

static bool haku_ensure_mfx_cache_locked(id<MTLDevice> dev) {
    if (g_mfxCache.failed) return false;
    if (g_mfxCache.initialized && (!dev || g_mfxCache.device == dev)) return true;
    if (!dev) dev = MTLCreateSystemDefaultDevice();
    if (!dev) {
        g_mfxCache.failed = true;
        return false;
    }
    id<MTLCommandQueue> q = [dev newCommandQueue];
    NSError *err = nil;
    id<MTLLibrary> lib = [dev newLibraryWithSource:kHakuMetalShaderSource options:nil error:&err];
    if (!q || !lib) {
        g_mfxCache.failed = true;
        return false;
    }

    g_mfxCache.device = dev;
    g_mfxCache.queue = q;
    g_mfxCache.psoPass = haku_build_mtl_pso(dev, lib, @"hakuVS", @"hakuPassthrough");
    g_mfxCache.psoPixel = haku_build_mtl_pso(dev, lib, @"hakuVS", @"hakuSharpBilinear");
    g_mfxCache.psoReconstruct = haku_build_mtl_pso(dev, lib, @"hakuVS", @"hakuReconstruct");
    g_mfxCache.psoFSR1 = haku_build_mtl_pso(dev, lib, @"hakuVS", @"hakuFSR1EASU");

    Class mfxCls = NSClassFromString(@"MTLFXSpatialScalerDescriptor");
    g_mfxCache.supportsMetalFX = (mfxCls != nil) && [mfxCls supportsDevice:dev];

    if (!g_mfxCache.psoPass || !g_mfxCache.psoPixel || !g_mfxCache.psoFSR1) {
        g_mfxCache.failed = true;
        return false;
    }
    g_mfxCache.initialized = true;
    return true;
}

static id<MTLTexture> haku_ensure_private_in_tex_locked(NSUInteger w, NSUInteger h, MTLTextureUsage extraUsage) {
    id<MTLTexture> cur = g_mfxCache.privateInTex;
    if (cur && g_mfxCache.inW == w && g_mfxCache.inH == h && (cur.usage & extraUsage) == extraUsage) {
        return cur;
    }
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
    td.storageMode = MTLStorageModePrivate;
    td.usage = MTLTextureUsageShaderRead | extraUsage;
    id<MTLTexture> tex = [g_mfxCache.device newTextureWithDescriptor:td];
    if (tex) {
        g_mfxCache.privateInTex = tex;
        g_mfxCache.inW = w;
        g_mfxCache.inH = h;
    }
    return tex;
}

static id<MTLFXSpatialScaler> haku_ensure_primary_mfx_locked(NSUInteger inW, NSUInteger inH, NSUInteger outW, NSUInteger outH, id<MTLTexture> *outTex) {
    if (!g_mfxCache.supportsMetalFX) return nil;
    if (g_mfxCache.primaryScaler && g_mfxCache.primaryOutTex &&
        g_mfxCache.pInW == inW && g_mfxCache.pInH == inH && g_mfxCache.pOutW == outW && g_mfxCache.pOutH == outH) {
        *outTex = g_mfxCache.primaryOutTex;
        return g_mfxCache.primaryScaler;
    }
    MTLFXSpatialScalerDescriptor *desc = [MTLFXSpatialScalerDescriptor new];
    desc.colorTextureFormat = MTLPixelFormatBGRA8Unorm;
    desc.outputTextureFormat = MTLPixelFormatBGRA8Unorm;
    desc.inputWidth = inW;
    desc.inputHeight = inH;
    desc.outputWidth = outW;
    desc.outputHeight = outH;
    desc.colorProcessingMode = MTLFXSpatialScalerColorProcessingModePerceptual;
    id<MTLFXSpatialScaler> scaler = [desc newSpatialScalerWithDevice:g_mfxCache.device];
    if (!scaler) return nil;

    MTLTextureDescriptor *od = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:outW height:outH mipmapped:NO];
    od.storageMode = MTLStorageModePrivate;
    od.usage = scaler.outputTextureUsage | MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
    id<MTLTexture> tex = [g_mfxCache.device newTextureWithDescriptor:od];
    if (!tex) return nil;

    g_mfxCache.primaryScaler = scaler;
    g_mfxCache.primaryOutTex = tex;
    g_mfxCache.pInW = inW;
    g_mfxCache.pInH = inH;
    g_mfxCache.pOutW = outW;
    g_mfxCache.pOutH = outH;
    *outTex = tex;
    return scaler;
}

static id<MTLFXSpatialScaler> haku_ensure_cascade_mfx_locked(NSUInteger inW, NSUInteger inH, NSUInteger outW, NSUInteger outH, id<MTLTexture> *outTex) {
    if (!g_mfxCache.supportsMetalFX) return nil;
    if (g_mfxCache.cascadeScaler && g_mfxCache.cascadeOutTex &&
        g_mfxCache.cInW == inW && g_mfxCache.cInH == inH && g_mfxCache.cOutW == outW && g_mfxCache.cOutH == outH) {
        *outTex = g_mfxCache.cascadeOutTex;
        return g_mfxCache.cascadeScaler;
    }
    MTLFXSpatialScalerDescriptor *desc = [MTLFXSpatialScalerDescriptor new];
    desc.colorTextureFormat = MTLPixelFormatBGRA8Unorm;
    desc.outputTextureFormat = MTLPixelFormatBGRA8Unorm;
    desc.inputWidth = inW;
    desc.inputHeight = inH;
    desc.outputWidth = outW;
    desc.outputHeight = outH;
    desc.colorProcessingMode = MTLFXSpatialScalerColorProcessingModePerceptual;
    id<MTLFXSpatialScaler> scaler = [desc newSpatialScalerWithDevice:g_mfxCache.device];
    if (!scaler) return nil;

    MTLTextureDescriptor *od = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:outW height:outH mipmapped:NO];
    od.storageMode = MTLStorageModePrivate;
    od.usage = scaler.outputTextureUsage | MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
    id<MTLTexture> tex = [g_mfxCache.device newTextureWithDescriptor:od];
    if (!tex) return nil;

    g_mfxCache.cascadeScaler = scaler;
    g_mfxCache.cascadeOutTex = tex;
    g_mfxCache.cInW = inW;
    g_mfxCache.cInH = inH;
    g_mfxCache.cOutW = outW;
    g_mfxCache.cOutH = outH;
    *outTex = tex;
    return scaler;
}

static id<MTLTexture> haku_ensure_easu_tex_locked(NSUInteger w, NSUInteger h) {
    if (g_mfxCache.easuOutTex && g_mfxCache.eW == w && g_mfxCache.eH == h) {
        return g_mfxCache.easuOutTex;
    }
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
    td.storageMode = MTLStorageModePrivate;
    td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    id<MTLTexture> tex = [g_mfxCache.device newTextureWithDescriptor:td];
    if (tex) {
        g_mfxCache.easuOutTex = tex;
        g_mfxCache.eW = w;
        g_mfxCache.eH = h;
    }
    return tex;
}

/* Encode upscaled version of sourceTex into targetTex (or targetPassDesc directly when presentOnly) */
static uint32_t haku_encode_upscale_pipeline_locked(
    id<MTLCommandBuffer> cmdBuf,
    id<MTLTexture> sourceTex,
    uint32_t mode,
    uint32_t outW,
    uint32_t outH,
    bool srcFlippedY,
    id<MTLTexture> finalTargetTex,
    float scaleX,
    float scaleY,
    bool adaptive,
    uint32_t *workW, uint32_t *workH, uint32_t *stages
) {
    NSUInteger srcW = sourceTex.width;
    NSUInteger srcH = sourceTex.height;
    if (srcW == 0 || srcH == 0 || !finalTargetTex) return 0;

    float reconstruction = 0.0f;
    id<MTLTexture> displayTex = sourceTex;
    id<MTLRenderPipelineState> finalPSO = g_mfxCache.psoPass;
    float finalFlipY = srcFlippedY ? 1.0f : 0.0f;
    uint32_t activeBackend = 4u; /* passthroughScaled */

    if (mode == 2u) {
        displayTex = sourceTex;
        finalPSO = g_mfxCache.psoPixel;
        activeBackend = 3u; /* metalPixel */
    } else if (mode == 1u) {
        double ratio = fmax((double)outW / (double)srcW, (double)outH / (double)srcH);
        bool didMetalFX = false;
        if (g_mfxCache.supportsMetalFX && ratio > 1.0) {
            if (!adaptive && ratio > 2.05) {
                NSUInteger midW = MIN((NSUInteger)outW, srcW * 2);
                NSUInteger midH = MIN((NSUInteger)outH, srcH * 2);
                id<MTLTexture> midTex = nil;
                id<MTLTexture> fxOutTex = nil;
                id<MTLFXSpatialScaler> s1 = haku_ensure_primary_mfx_locked(srcW, srcH, midW, midH, &midTex);
                id<MTLFXSpatialScaler> s2 = s1 ? haku_ensure_cascade_mfx_locked(midW, midH, outW, outH, &fxOutTex) : nil;
                if (s1 && s2 && midTex && fxOutTex) {
                    MTLTextureUsage inUsage = s1.colorTextureUsage | (srcFlippedY ? MTLTextureUsageRenderTarget : 0);
                    id<MTLTexture> inTex = haku_ensure_private_in_tex_locked(srcW, srcH, inUsage);
                    if (inTex) {
                        if (srcFlippedY) {
                            /* Flip vertically into private texture before MetalFX so MetalFX spatial filters run right-side up */
                            MTLRenderPassDescriptor *flipRPD = [MTLRenderPassDescriptor renderPassDescriptor];
                            flipRPD.colorAttachments[0].texture = inTex;
                            flipRPD.colorAttachments[0].loadAction = MTLLoadActionDontCare;
                            flipRPD.colorAttachments[0].storeAction = MTLStoreActionStore;
                            HakuMetalUniforms fu = { 1.0f, 1.0f, 1.0f, 0.0f, (float)srcW, (float)srcH };
                            id<MTLRenderCommandEncoder> fe = [cmdBuf renderCommandEncoderWithDescriptor:flipRPD];
                            [fe setRenderPipelineState:g_mfxCache.psoPass];
                            [fe setVertexBytes:&fu length:sizeof(fu) atIndex:0];
                            [fe setFragmentTexture:sourceTex atIndex:0];
                            [fe drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                            [fe endEncoding];
                        } else {
                            id<MTLBlitCommandEncoder> blit = [cmdBuf blitCommandEncoder];
                            [blit copyFromTexture:sourceTex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(srcW, srcH, 1) toTexture:inTex destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
                            [blit endEncoding];
                        }
                        s1.colorTexture = inTex;
                        s1.outputTexture = midTex;
                        s1.inputContentWidth = srcW;
                        s1.inputContentHeight = srcH;
                        [s1 encodeToCommandBuffer:cmdBuf];

                        s2.colorTexture = midTex;
                        s2.outputTexture = fxOutTex;
                        s2.inputContentWidth = midW;
                        s2.inputContentHeight = midH;
                        [s2 encodeToCommandBuffer:cmdBuf];

                        displayTex = fxOutTex;
                        finalFlipY = 0.0f;
                        activeBackend = 1u; /* metalFX */
                        didMetalFX = true;
                    }
                }
            } else {
                id<MTLTexture> fxOutTex = nil;
                id<MTLFXSpatialScaler> s1 = haku_ensure_primary_mfx_locked(srcW, srcH, outW, outH, &fxOutTex);
                if (s1 && fxOutTex) {
                    MTLTextureUsage inUsage = s1.colorTextureUsage | (srcFlippedY ? MTLTextureUsageRenderTarget : 0);
                    id<MTLTexture> inTex = haku_ensure_private_in_tex_locked(srcW, srcH, inUsage);
                    if (inTex) {
                        if (srcFlippedY) {
                            MTLRenderPassDescriptor *flipRPD = [MTLRenderPassDescriptor renderPassDescriptor];
                            flipRPD.colorAttachments[0].texture = inTex;
                            flipRPD.colorAttachments[0].loadAction = MTLLoadActionDontCare;
                            flipRPD.colorAttachments[0].storeAction = MTLStoreActionStore;
                            HakuMetalUniforms fu = { 1.0f, 1.0f, 1.0f, 0.0f, (float)srcW, (float)srcH };
                            id<MTLRenderCommandEncoder> fe = [cmdBuf renderCommandEncoderWithDescriptor:flipRPD];
                            [fe setRenderPipelineState:g_mfxCache.psoPass];
                            [fe setVertexBytes:&fu length:sizeof(fu) atIndex:0];
                            [fe setFragmentTexture:sourceTex atIndex:0];
                            [fe drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                            [fe endEncoding];
                        } else {
                            id<MTLBlitCommandEncoder> blit = [cmdBuf blitCommandEncoder];
                            [blit copyFromTexture:sourceTex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(srcW, srcH, 1) toTexture:inTex destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
                            [blit endEncoding];
                        }
                        s1.colorTexture = inTex;
                        s1.outputTexture = fxOutTex;
                        s1.inputContentWidth = srcW;
                        s1.inputContentHeight = srcH;
                        [s1 encodeToCommandBuffer:cmdBuf];

                        displayTex = fxOutTex;
                        finalFlipY = 0.0f;
                        activeBackend = 1u; /* metalFX */
                        didMetalFX = true;
                    }
                }
            }
        }
        if (!didMetalFX) {
            // Also bound the fallback when a spatial scaler failed to allocate.
            if (adaptive && ratio > 2.0) {
                outW = (uint32_t)srcW * 2;
                outH = (uint32_t)srcH * 2;
            }
            // An exact fit can render EASU straight into the drawable. Keep
            // the intermediate texture when scaling further or letterboxing.
            bool direct = finalTargetTex.width == outW && finalTargetTex.height == outH &&
                          scaleX == 1.0f && scaleY == 1.0f;
            id<MTLTexture> easuTex = direct ? nil : haku_ensure_easu_tex_locked(outW, outH);
            if (direct) {
                finalPSO = g_mfxCache.psoFSR1;
                activeBackend = 2u;
            } else if (easuTex) {
                MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
                rpd.colorAttachments[0].texture = easuTex;
                rpd.colorAttachments[0].loadAction = MTLLoadActionDontCare;
                rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
                HakuMetalUniforms eu = { 1.0f, 1.0f, srcFlippedY ? 1.0f : 0.0f, 0.0f, (float)srcW, (float)srcH };
                id<MTLRenderCommandEncoder> ee = [cmdBuf renderCommandEncoderWithDescriptor:rpd];
                [ee setRenderPipelineState:g_mfxCache.psoFSR1];
                [ee setVertexBytes:&eu length:sizeof(eu) atIndex:0];
                [ee setFragmentBytes:&eu length:sizeof(eu) atIndex:0];
                [ee setFragmentTexture:sourceTex atIndex:0];
                [ee drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                [ee endEncoding];

                displayTex = easuTex;
                finalFlipY = 0.0f;
                activeBackend = 2u; /* metalFSR1 */
            }
        }
    }

    // Only reconstruct a residual enlargement after an actual spatial pass.
    // Exact output, letterboxed downscaling, direct EASU and legacy modes
    // retain their original sampling. No extra texture or render pass.
    if (adaptive && (activeBackend == 1u || activeBackend == 2u) &&
        displayTex != sourceTex && g_mfxCache.psoReconstruct) {
        float remaining = fminf(scaleX * finalTargetTex.width / displayTex.width,
                                scaleY * finalTargetTex.height / displayTex.height);
        if (remaining > 1.0f) {
            reconstruction = fminf((remaining - 1.0f) * 1.1f, 0.72f);
            finalPSO = g_mfxCache.psoReconstruct;
        }
    }

    MTLRenderPassDescriptor *finalRPD = [MTLRenderPassDescriptor renderPassDescriptor];
    finalRPD.colorAttachments[0].texture = finalTargetTex;
    finalRPD.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 1.0);
    finalRPD.colorAttachments[0].loadAction = MTLLoadActionClear;
    finalRPD.colorAttachments[0].storeAction = MTLStoreActionStore;

    HakuMetalUniforms fu = {
        scaleX,
        scaleY,
        finalFlipY,
        reconstruction,
        (float)displayTex.width,
        (float)displayTex.height
    };
    id<MTLRenderCommandEncoder> enc = [cmdBuf renderCommandEncoderWithDescriptor:finalRPD];
    [enc setRenderPipelineState:finalPSO];
    [enc setVertexBytes:&fu length:sizeof(fu) atIndex:0];
    [enc setFragmentBytes:&fu length:sizeof(fu) atIndex:0];
    [enc setFragmentTexture:displayTex atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];

    *workW = activeBackend == 2u ? outW : (uint32_t)displayTex.width;
    *workH = activeBackend == 2u ? outH : (uint32_t)displayTex.height;
    *stages = activeBackend == 1u ? (!adaptive && (double)outW / srcW > 2.05 ? 2 : 1)
                                 : activeBackend == 2u ? 1 : 0;
    return activeBackend;
}

// State values mirror PresentationInfo.State. Publish a complete, revision-matched frame.
enum { HakuActive = 1, HakuNoGrowth, HakuFinalOnly, HakuUnavailable, HakuOriginal };
static void haku_publish_frame(uint32_t rev, uint32_t backend, uint32_t state,
                               uint32_t sw, uint32_t sh, uint32_t ww, uint32_t wh,
                               uint32_t dw, uint32_t dh, uint32_t stages) {
    if (!g_shm || (rev & 1) || rev != __atomic_load_n(&g_shm->requestRevision, __ATOMIC_ACQUIRE)) return;
    uint32_t seq = __atomic_load_n(&g_shm->reportSequence, __ATOMIC_RELAXED);
    if ((seq & 1) || !__atomic_compare_exchange_n(&g_shm->reportSequence, &seq, seq + 1,
                                                  false, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) return;
    __atomic_store_n(&g_shm->upscaleActiveBackend, backend, __ATOMIC_RELAXED);
    g_shm->upscaleSrcWidth = sw;
    g_shm->upscaleSrcHeight = sh;
    g_shm->upscaleOutWidth = ww;
    g_shm->upscaleOutHeight = wh;
    g_shm->displayWidth = dw;
    g_shm->displayHeight = dh;
    g_shm->presentationState = state;
    g_shm->stageCount = stages;
    g_shm->reportedRevision = rev;
    if (state == HakuActive) g_shm->upscalePassesApplied++;
    __atomic_store_n(&g_shm->reportSequence, seq + 2, __ATOMIC_RELEASE);
}

// One producer and at most one in-flight GPU reader per GL slot. The
// producer can return to the game while Metal finishes the previous copy.
// A resize repaint uses tryLock so it never waits on a GL thread that may
// itself be trying to attach a view on the main thread.
@interface HakuSurfaceGate : NSLock
@property (nonatomic, strong) id<MTLCommandBuffer> reader;
@property (nonatomic) BOOL synchronous;
@end
@implementation HakuSurfaceGate
@end

static void haku_wait_for_reader(HakuSurfaceGate *gate) {
    id<MTLCommandBuffer> reader = gate.reader;
    if (!reader) return;
    [reader waitUntilCompleted];
    if (reader.status != MTLCommandBufferStatusCompleted) gate.synchronous = YES;
    gate.reader = nil;
}

@interface HakuMetalPresenterView : NSView {
    HakuSurfaceGate *_lastGate;
    uint32_t _validatedRevision;
    BOOL _validatedGL;
    os_unfair_lock _lock;
    id<MTLTexture> _lastSrcTex;
    BOOL _lastFlippedY;
    uint32_t _lastSrcW;
    uint32_t _lastSrcH;
    void *_cgUploadBuf;
    size_t _cgUploadCap;
    id<MTLTexture> _cgTex;
    NSUInteger _cgTexW;
    NSUInteger _cgTexH;
    CGSize _cachedLogicalSize;
    CGFloat _cachedBackingScale;
    BOOL _dragging;
    uint32_t _stableWidth, _stableHeight, _stableSourceW, _stableSourceH, _stableRevision;
}
@property (nonatomic, readonly) CAMetalLayer *metalLayer;
- (void)syncViewportLogicalSize:(CGSize)logicalSize backingScale:(CGFloat)backingScale;
- (BOOL)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY gate:(HakuSurfaceGate *)gate allowOverlap:(BOOL)allowOverlap;
- (void)presentCGImage:(CGImageRef)image;
- (void)reapplyLastFrameIfAny;
@end

@implementation HakuMetalPresenterView

static CGFloat haku_default_backing_scale(NSWindow *win) {
    if (win) {
        if (win.backingScaleFactor > 0.0) return win.backingScaleFactor;
        if (win.screen && win.screen.backingScaleFactor > 0.0) return win.screen.backingScaleFactor;
    }
    NSScreen *mainScreen = [NSScreen mainScreen];
    if (mainScreen && mainScreen.backingScaleFactor > 0.0) return mainScreen.backingScaleFactor;
    return 1.0;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _lock = OS_UNFAIR_LOCK_INIT;
        _cachedLogicalSize = frameRect.size;
        _cachedBackingScale = haku_default_backing_scale(nil);
        self.wantsLayer = YES;
        self.layerContentsRedrawPolicy = NSViewLayerContentsRedrawDuringViewResize;
        self.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    }
    return self;
}

// Wine's default OpenGL surface carries window RGB values. AppKit can assign
// sRGB to a new Metal layer, which would convert those values a second time.
- (void)syncWindowColorSpace {
    NSWindow *window = self.window;
    if (!window) return;
    NSColorSpace *space = window.colorSpace ?: window.screen.colorSpace;
    CGColorSpaceRef profile = space.CGColorSpace;
    CAMetalLayer *layer = self.metalLayer;
    if (layer.colorspace != profile &&
        (!profile || !layer.colorspace || !CFEqual(profile, layer.colorspace))) {
        layer.colorspace = profile;
    }
}

- (void)viewWillStartLiveResize {
    [super viewWillStartLiveResize];
    os_unfair_lock_lock(&_lock);
    _dragging = YES;
    os_unfair_lock_unlock(&_lock);
}

- (void)viewDidEndLiveResize {
    [super viewDidEndLiveResize];
    os_unfair_lock_lock(&_lock);
    _dragging = NO;
    os_unfair_lock_unlock(&_lock);
    [self reapplyLastFrameIfAny];
}

- (void)viewDidChangeBackingProperties {
    [super viewDidChangeBackingProperties];
    [self syncWindowColorSpace];
}

- (void)syncViewportLogicalSize:(CGSize)logicalSize backingScale:(CGFloat)backingScale {
    [self syncWindowColorSpace];
    os_unfair_lock_lock(&_lock);
    if (logicalSize.width >= 1.0 && logicalSize.height >= 1.0) {
        _cachedLogicalSize = logicalSize;
    }
    if (backingScale >= 1.0) {
        _cachedBackingScale = backingScale;
    }
    os_unfair_lock_unlock(&_lock);
}

- (void)dealloc {
    if (_cgUploadBuf) {
        free(_cgUploadBuf);
        _cgUploadBuf = NULL;
        _cgUploadCap = 0;
    }
}

- (CALayer *)makeBackingLayer {
    CAMetalLayer *layer = [CAMetalLayer layer];
    layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    layer.framebufferOnly = YES;
    layer.opaque = YES;
    layer.contentsGravity = kCAGravityResizeAspect;
    if ([layer respondsToSelector:@selector(setDisplaySyncEnabled:)]) {
        layer.displaySyncEnabled = NO;
    }
    return layer;
}

- (CAMetalLayer *)metalLayer {
    return (CAMetalLayer *)self.layer;
}

- (NSView *)hitTest:(NSPoint)point {
    (void)point;
    return nil; /* 100% mouse & keyboard transparent */
}

- (BOOL)presentSourceTextureLocked:(id<MTLTexture>)srcTex srcW:(uint32_t)srcW srcH:(uint32_t)srcH flipY:(BOOL)flipY gate:(HakuSurfaceGate *)gate {
    if (!srcTex || srcW == 0 || srcH == 0) return NO;

    os_unfair_lock_lock(&g_mfxCacheLock);
    if (!haku_ensure_mfx_cache_locked(nil)) {
        os_unfair_lock_unlock(&g_mfxCacheLock);
        return NO;
    }
    id<MTLDevice> dev = g_mfxCache.device;
    id<MTLCommandQueue> queue = g_mfxCache.queue;

    CAMetalLayer *layer = self.metalLayer;
    if (!layer.device) {
        layer.device = dev;
    }

    uint32_t rev = g_shm ? __atomic_load_n(&g_shm->requestRevision, __ATOMIC_ACQUIRE) : 0;
    uint32_t mode = haku_current_upscale_mode();
    float factor = haku_current_upscale_factor();
    uint32_t upW = srcW, upH = srcH;
    bool adaptive = g_shm && g_shm->upscaleScaleFactor == 0;
    if (!adaptive) haku_compute_safe_upscale_size(srcW, srcH, factor, &upW, &upH);

    /* Compute window drawable pixel dimensions using thread-safe cached bounds/backing scale */
    CGSize boundsSz = _cachedLogicalSize;
    CGFloat backing = _cachedBackingScale;
    if ([NSThread isMainThread]) {
        boundsSz = self.bounds.size;
        backing = haku_default_backing_scale(self.window);
        _cachedLogicalSize = boundsSz;
        _cachedBackingScale = backing;
    }
    if (boundsSz.width < 1.0 || boundsSz.height < 1.0) {
        boundsSz = CGSizeMake(srcW, srcH);
    }
    if (backing < 1.0) backing = 1.0;
    uint32_t winPixW = (uint32_t)llround(fmax(boundsSz.width, 1.0) * backing);
    uint32_t winPixH = (uint32_t)llround(fmax(boundsSz.height, 1.0) * backing);


    // The physical drawable follows the window. MetalFX renders into its
    // own offscreen texture. Pixel art uses the drawable as its sampling grid.
    double ratio = !adaptive && mode == 2 ? fmax((double)upW / winPixW, (double)upH / winPixH) : 1.0;
    ratio = fmin(fmax(1.0, ratio), fmin((double)HAKU_MAX_SAFE_OUT_W / winPixW,
                                        (double)HAKU_MAX_SAFE_OUT_H / winPixH));
    uint32_t targetW = MAX(1u, (uint32_t)llround(winPixW * ratio));
    uint32_t targetH = MAX(1u, (uint32_t)llround(winPixH * ratio));

    if ((uint32_t)llround(layer.drawableSize.width) != targetW ||
        (uint32_t)llround(layer.drawableSize.height) != targetH) {
        layer.drawableSize = CGSizeMake(targetW, targetH);
    }
    layer.contentsScale = backing;

    CGRect fit = HakuFitRect(CGSizeMake(srcW, srcH), CGRectMake(0, 0, targetW, targetH));
    float scaleX = fit.size.width / targetW;
    float scaleY = fit.size.height / targetH;

    CGRect visible = HakuFitRect(CGSizeMake(srcW, srcH), CGRectMake(0, 0, winPixW, winPixH));
    uint32_t dw = (uint32_t)llround(visible.size.width), dh = (uint32_t)llround(visible.size.height);
    uint32_t state = mode ? HakuActive : HakuOriginal;
    if (adaptive && mode) {
        double scale = fmin(fit.size.width / srcW, fit.size.height / srcH);
        if (mode == 1 && g_shm->limitWidth)
            scale = fmin(scale, (double)g_shm->limitWidth / srcW);
        if (scale <= 1.0 || llround(srcW * scale) <= srcW || llround(srcH * scale) <= srcH) {
            state = HakuNoGrowth;
            mode = 0;
        } else {
            upW = (uint32_t)llround(srcW * scale);
            upH = (uint32_t)llround(srcH * scale);
        }
    }
    // Keep the scaler size stable during a continuous drag. Only the display
    // grid changes. No frame reuse across games, source changes or requests.
    if (adaptive && mode == 1) {
        if (_dragging && _stableSourceW == srcW && _stableSourceH == srcH && rev == _stableRevision) {
            upW = _stableWidth;
            upH = _stableHeight;
        } else {
            _stableSourceW = srcW;
            _stableSourceH = srcH;
            _stableWidth = upW;
            _stableHeight = upH;
            _stableRevision = rev;
        }
    }
    uint32_t stages = 0;
    id<CAMetalDrawable> drawable = [layer nextDrawable];
    if (!drawable) {
        os_unfair_lock_unlock(&g_mfxCacheLock);
        return NO;
    }
    id<MTLCommandBuffer> cmdBuf = [queue commandBuffer];
    if (!cmdBuf) {
        os_unfair_lock_unlock(&g_mfxCacheLock);
        return NO;
    }

    uint32_t activeBackend = haku_encode_upscale_pipeline_locked(
        cmdBuf,
        srcTex,
        mode,
        upW,
        upH,
        flipY,
        drawable.texture,
        scaleX,
        scaleY, adaptive, &upW, &upH, &stages
    );
    os_unfair_lock_unlock(&g_mfxCacheLock);

    [cmdBuf presentDrawable:drawable];
    if (gate && !gate.synchronous && !_dragging && _validatedGL && _validatedRevision == rev &&
        activeBackend > 0 && activeBackend < 4 && state == HakuActive) {
        // Only steady GL playback is eligible. Publish on completion,
        // checking the revision again if settings changed during the frame.
        uint32_t ww = activeBackend == 3 ? dw : upW;
        uint32_t wh = activeBackend == 3 ? dh : upH;
        [cmdBuf addCompletedHandler:^(id<MTLCommandBuffer> completed) {
            uint32_t result = completed.status == MTLCommandBufferStatusCompleted ? state : HakuUnavailable;
            haku_publish_frame(rev, activeBackend, result, srcW, srcH, ww, wh, dw, dh, stages);
        }];
        gate.reader = cmdBuf;
        [cmdBuf commit];
        return YES;
    }
    [cmdBuf commit];
    [cmdBuf waitUntilCompleted];

    _validatedGL = srcTex.iosurface && !cmdBuf.error && activeBackend > 0 &&
                   activeBackend < 4 && state == HakuActive;
    _validatedRevision = rev;
    if (cmdBuf.error || (mode && activeBackend == 4)) state = HakuUnavailable;
    if (activeBackend == 3) { upW = dw; upH = dh; }
    if (haku_render_debug()) {
        static _Thread_local unsigned count;
        if ((count++ % 120) == 0)
            fprintf(stderr,"Presenter backend=%u src=%ux%u work=%ux%u display=%ux%u state=%u\n",
                    activeBackend,srcW,srcH,upW,upH,dw,dh,state);
    }
    haku_publish_frame(rev, activeBackend, state, srcW, srcH, upW, upH, dw, dh, stages);
    return !cmdBuf.error;
}

- (BOOL)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY gate:(HakuSurfaceGate *)gate allowOverlap:(BOOL)allowOverlap {
    if (!surface || w == 0 || h == 0) return NO;

    os_unfair_lock_lock(&g_mfxCacheLock);
    if (!haku_ensure_mfx_cache_locked(nil)) {
        os_unfair_lock_unlock(&g_mfxCacheLock);
        return NO;
    }
    id<MTLDevice> device = g_mfxCache.device;
    os_unfair_lock_unlock(&g_mfxCacheLock);

    os_unfair_lock_lock(&_lock);
    // Reuse only the binding. The producer still writes fresh pixels to
    // this surface every frame, with the same GL and Metal completion fences.
    id<MTLTexture> tex = _lastSrcTex;
    if (tex.iosurface != surface || tex.device != device || tex.width != w || tex.height != h) {
        MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:
            MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
        td.usage = MTLTextureUsageShaderRead;
        tex = [device newTextureWithDescriptor:td iosurface:surface plane:0];
        if (!tex) {
            os_unfair_lock_unlock(&_lock);
            return NO;
        }
    }
    BOOL steady = _lastGate == gate && _lastSrcTex == tex && allowOverlap;
    _lastGate = gate;
    _lastSrcTex = tex;
    _lastSrcW = w;
    _lastSrcH = h;
    _lastFlippedY = flipY;
    BOOL ok = [self presentSourceTextureLocked:tex srcW:w srcH:h flipY:flipY gate:steady ? gate : nil];
    os_unfair_lock_unlock(&_lock);
    return ok;
}

- (void)presentCGImage:(CGImageRef)image {
    if (!image) return;
    uint32_t w = (uint32_t)CGImageGetWidth(image);
    uint32_t h = (uint32_t)CGImageGetHeight(image);
    if (w < 240 || h < 180) return;

    os_unfair_lock_lock(&g_mfxCacheLock);
    if (!haku_ensure_mfx_cache_locked(nil)) {
        os_unfair_lock_unlock(&g_mfxCacheLock);
        return;
    }
    id<MTLDevice> dev = g_mfxCache.device;
    os_unfair_lock_unlock(&g_mfxCacheLock);

    os_unfair_lock_lock(&_lock);
    size_t rowBytes = (size_t)w * 4u;
    size_t needed = rowBytes * (size_t)h;
    if (!_cgUploadBuf || _cgUploadCap < needed) {
        free(_cgUploadBuf);
        _cgUploadBuf = malloc(needed);
        _cgUploadCap = _cgUploadBuf ? needed : 0;
    }
    if (!_cgUploadBuf) {
        os_unfair_lock_unlock(&_lock);
        return;
    }

    // Convert tagged CG input once, into the same space as the presenter.
    CGColorSpaceRef profile = self.metalLayer.colorspace;
    CGColorSpaceRef cs = profile ? CGColorSpaceRetain(profile) : CGColorSpaceCreateDeviceRGB();
    CGBitmapInfo info = (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | (CGBitmapInfo)kCGBitmapByteOrder32Little;
    CGContextRef ctx = CGBitmapContextCreate(_cgUploadBuf, w, h, 8, rowBytes, cs, info);
    CGColorSpaceRelease(cs);
    if (!ctx) {
        os_unfair_lock_unlock(&_lock);
        return;
    }
    CGContextSetBlendMode(ctx, kCGBlendModeCopy);
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), image);
    CGContextRelease(ctx);

    if (!_cgTex || _cgTexW != w || _cgTexH != h) {
        MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
        td.storageMode = MTLStorageModeShared;
        td.usage = MTLTextureUsageShaderRead;
        _cgTex = [dev newTextureWithDescriptor:td];
        _cgTexW = w;
        _cgTexH = h;
    }
    if (!_cgTex) {
        os_unfair_lock_unlock(&_lock);
        return;
    }

    [_cgTex replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0 withBytes:_cgUploadBuf bytesPerRow:rowBytes];
    _lastGate = nil;
    _lastSrcTex = _cgTex;
    _lastSrcW = w;
    _lastSrcH = h;
    _lastFlippedY = NO;
    [self presentSourceTextureLocked:_cgTex srcW:w srcH:h flipY:NO gate:nil];
    os_unfair_lock_unlock(&_lock);
}

- (void)reapplyLastFrameIfAny {
    os_unfair_lock_lock(&_lock);
    id<MTLTexture> tex = _lastSrcTex;
    uint32_t w = _lastSrcW;
    uint32_t h = _lastSrcH;
    BOOL flip = _lastFlippedY;
    HakuSurfaceGate *gate = _lastGate;
    if (tex && w > 0 && h > 0 && (!gate || [gate tryLock])) {
        haku_wait_for_reader(gate);
        [self presentSourceTextureLocked:tex srcW:w srcH:h flipY:flip gate:nil];
        [gate unlock];
    }
    os_unfair_lock_unlock(&_lock);
}

@end

/* ========================================================================= */
/* 3b. WineWindow Single-Window Aspect-Locked Resize & Mouse Coordinate Map  */
/* ========================================================================= */

@interface HakuWindowScaleState : NSObject
@property (nonatomic) NSRect beforeFullscreen;
@property (nonatomic) BOOL fullscreenTransition;
@property (atomic) BOOL applyingWineFrame;
@property (atomic, assign) uint64_t lastGLFrameNS;
@property (atomic, assign) CGSize nativeContentSize;
@property (atomic, assign) BOOL hasNativeContentSize;
@property (atomic, assign) BOOL isUserResized;
@property (atomic, assign) CGFloat lastBackingScale;
@property (nonatomic, strong) NSEvent *pendingEdgeDown;
@property (nonatomic) NSRect edgeStartFrame;
@property (atomic, strong) HakuMetalPresenterView *presenterView;
@end

@implementation HakuWindowScaleState
@end

static const void *kHakuWindowScaleKey = &kHakuWindowScaleKey;
static NSHashTable<NSWindow *> *g_trackedWineWindows = nil;
static os_unfair_lock g_wineWinLock = OS_UNFAIR_LOCK_INIT;

static HakuWindowScaleState *haku_scale_state_for_window(NSWindow *win, BOOL createIfMissing) {
    if (!win) return nil;
    HakuWindowScaleState *st = objc_getAssociatedObject(win, kHakuWindowScaleKey);
    if (!st && createIfMissing) {
        st = [HakuWindowScaleState new];
        objc_setAssociatedObject(win, kHakuWindowScaleKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        os_unfair_lock_lock(&g_wineWinLock);
        if (!g_trackedWineWindows) {
            g_trackedWineWindows = [NSHashTable weakObjectsHashTable];
        }
        [g_trackedWineWindows addObject:win];
        os_unfair_lock_unlock(&g_wineWinLock);
    }
    return st;
}

static void haku_sync_window_resized_shm(void) {
    if (!g_shm) return;
    BOOL anyResized = NO;
    os_unfair_lock_lock(&g_wineWinLock);
    if (g_trackedWineWindows) {
        for (NSWindow *w in g_trackedWineWindows) {
            HakuWindowScaleState *st = objc_getAssociatedObject(w, kHakuWindowScaleKey);
            if (st.isUserResized) {
                anyResized = YES;
                break;
            }
        }
    }
    os_unfair_lock_unlock(&g_wineWinLock);
    __atomic_store_n(&g_shm->windowResizedActive, anyResized ? 1u : 0u, __ATOMIC_RELAXED);
}

static void haku_publish_original_state(HakuWindowScaleState *st,
                                        uint32_t srcW, uint32_t srcH,
                                        uint32_t displayW, uint32_t displayH,
                                        bool forcePublish) {
    if (!g_shm) return;
    uint32_t rev = __atomic_load_n(&g_shm->requestRevision, __ATOMIC_ACQUIRE);
    uint32_t repRev = __atomic_load_n(&g_shm->reportedRevision, __ATOMIC_RELAXED);
    uint32_t prevBackend = __atomic_load_n(&g_shm->upscaleActiveBackend, __ATOMIC_RELAXED);
    uint32_t prevState = __atomic_load_n(&g_shm->presentationState, __ATOMIC_RELAXED);
    if (!forcePublish && repRev == rev && prevBackend == 0u && prevState == HakuOriginal) {
        return;
    }
    CGSize nativeSz = st ? st.nativeContentSize : CGSizeZero;
    if (srcW == 0 || srcH == 0) {
        srcW = (uint32_t)llround(fmax(nativeSz.width, 0.0));
        srcH = (uint32_t)llround(fmax(nativeSz.height, 0.0));
    }
    if (displayW == 0 || displayH == 0) {
        CGFloat backing = (st && st.lastBackingScale > 0.0) ? st.lastBackingScale : haku_default_backing_scale(nil);
        if (nativeSz.width > 0.0 && nativeSz.height > 0.0) {
            displayW = (uint32_t)llround(nativeSz.width * backing);
            displayH = (uint32_t)llround(nativeSz.height * backing);
        } else {
            displayW = srcW;
            displayH = srcH;
        }
    }
    if (srcW > 0 && srcH > 0) {
        haku_publish_frame(rev, 0u, HakuOriginal, srcW, srcH, 0u, 0u, displayW, displayH, 0u);
    } else {
        __atomic_store_n(&g_shm->upscaleActiveBackend, 0u, __ATOMIC_RELAXED);
    }
}

static void haku_ensure_presenter_attached_on_main(NSWindow *win, BOOL visible) {
    if (!win) return;
    void (^work)(void) = ^{
        HakuWindowScaleState *st = haku_scale_state_for_window(win, YES);
        NSView *cv = win.contentView;
        if (!cv) return;
        if (!st.presenterView) {
            HakuMetalPresenterView *pv = [[HakuMetalPresenterView alloc] initWithFrame:cv.bounds];
            pv.hidden = !visible;
            [cv addSubview:pv positioned:NSWindowAbove relativeTo:nil];
            st.presenterView = pv;
        }
        if (st.presenterView.superview != cv) {
            [cv addSubview:st.presenterView positioned:NSWindowAbove relativeTo:nil];
            st.presenterView.frame = cv.bounds;
        } else if (!NSEqualRects(st.presenterView.frame, cv.bounds)) {
            st.presenterView.frame = cv.bounds;
        }
        [st.presenterView syncViewportLogicalSize:cv.bounds.size backingScale:win.backingScaleFactor];
        if (st.presenterView.hidden != !visible) {
            st.presenterView.hidden = !visible;
        }
    };
    if ([NSThread isMainThread]) {
        work();
    } else {
        dispatch_async(dispatch_get_main_queue(), work);
    }
}

static dispatch_source_t g_presenterWatcherTimer = nil;

static bool haku_prefer_gl_frame(HakuWindowScaleState *st) {
    uint64_t last = st.lastGLFrameNS;
    // Wine may repaint an empty, display-sized CG layer while the GL thread
    // pauses on minimize. Keep the last game texture across that pause.
    return last && (st.isUserResized || haku_real_continuous_ns() - last < 500000000ull);
}

static void haku_present_static_window_frame_if_needed(NSWindow *win, HakuWindowScaleState *st) {
    if (!win || !st) return;
    if (haku_prefer_gl_frame(st)) return;
    id contents = win.contentView.layer.contents;
    if (contents && CFGetTypeID((__bridge CFTypeRef)contents) == CGImageGetTypeID()) {
        CGImageRef cgImg = (__bridge CGImageRef)contents;
        size_t w = CGImageGetWidth(cgImg);
        size_t h = CGImageGetHeight(cgImg);
        if (w >= 240 && h >= 180) {
            haku_ensure_presenter_attached_on_main(win, YES);
            if (st.presenterView) {
                [st.presenterView presentCGImage:cgImg];
                return;
            }
        }
    }
    if (st.presenterView) {
        [st.presenterView reapplyLastFrameIfAny];
    }
}

static void haku_update_wine_window_geometry_state(NSWindow *win) {
    if (!win || !win.contentView) return;
    CGSize sz = win.contentView.bounds.size;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st.applyingWineFrame) return;
    if (!st.hasNativeContentSize && (sz.width < 320.0 || sz.height < 200.0)) return;
    if (!st) st = haku_scale_state_for_window(win, YES);
    st.lastBackingScale = haku_default_backing_scale(win);
    if (!st.hasNativeContentSize) {
        st.nativeContentSize = sz;
        st.hasNativeContentSize = YES;
        win.contentAspectRatio = sz;
        win.contentMinSize = HakuAspectSize(sz, sz, CGSizeZero);
        win.contentMaxSize = NSMakeSize(16384.0, 16384.0);
    }
    BOOL resizedNow = (fabs(sz.width - st.nativeContentSize.width) >= 0.5) ||
                      (fabs(sz.height - st.nativeContentSize.height) >= 0.5);
    st.isUserResized = resizedNow;
    haku_sync_window_resized_shm();

    BOOL needPresenter = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f) || resizedNow;
    if (needPresenter && !st.presenterView) {
        haku_ensure_presenter_attached_on_main(win, YES);
    }
    if (st.presenterView) {
        st.presenterView.frame = win.contentView.bounds;
        [st.presenterView syncViewportLogicalSize:win.contentView.bounds.size backingScale:win.backingScaleFactor];
        st.presenterView.hidden = !needPresenter;
        if (needPresenter) {
            haku_present_static_window_frame_if_needed(win, st);
        }
    }
}

// macdrv_get_window_frame also queries this value directly, e.g. during
// minimize/restore. Return the same virtual client as the frame-change event.
static NSRect (*g_origFractionalFrame)(id, SEL);
static NSRect haku_WineWindow_fractionalFrame(id selfObj, SEL sel) {
    NSWindow *win = selfObj;
    NSRect frame = g_origFractionalFrame(selfObj, sel);
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (!st.isUserResized || st.applyingWineFrame || st.fullscreenTransition) return frame;
    NSRect client = [win contentRectForFrameRect:frame];
    client.origin.y = NSMaxY(client) - st.nativeContentSize.height;
    client.size = st.nativeContentSize;
    return [win frameRectForContentRect:client];
}

// Only Wine's client-size request can change the game's native resolution.
// AppKit also calls setFrameAndWineFrame on focus changes and fullscreen exit.
static void (*g_origWineWinSetFrameFromWine)(id, SEL, CGRect) = NULL;
static void haku_WineWindow_setFrameFromWine(id selfObj, SEL cmd, CGRect client) {
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (haku_render_debug()) fprintf(stderr,"Wine client %.0fx%.0f native %.0fx%.0f fullscreen=%d resize=%d\n", client.size.width, client.size.height, st.nativeContentSize.width, st.nativeContentSize.height, !!(win.styleMask & NSWindowStyleMaskFullScreen), st.isUserResized);
    if (st.hasNativeContentSize) {
        if (st.fullscreenTransition || (win.styleMask & NSWindowStyleMaskFullScreen)) return;
        CGSize native = st.nativeContentSize;
        if (st.isUserResized && (CGSizeEqualToSize(client.size, native) ||
                                 CGSizeEqualToSize(client.size, win.contentView.bounds.size))) return;
    }
    st.applyingWineFrame = YES;
    @try {
        if (g_origWineWinSetFrameFromWine) g_origWineWinSetFrameFromWine(selfObj, cmd, client);
    } @finally {
        st.applyingWineFrame = NO;
    }
    if (client.size.width >= 320 && client.size.height >= 200 && win.contentView) {
        st = haku_scale_state_for_window(win, YES);
        st.hasNativeContentSize = NO;
        haku_update_wine_window_geometry_state(win);
    }
}

static void (*g_origWineWinSetStyleMask)(id, SEL, NSWindowStyleMask) = NULL;
static void haku_WineWindow_setStyleMask(id selfObj, SEL _cmd, NSWindowStyleMask mask) {
    NSWindow *win = (NSWindow *)selfObj;
    CGSize sz = win.contentView ? win.contentView.bounds.size : NSZeroSize;
    if (sz.width >= 320.0 && sz.height >= 200.0 && (mask & NSWindowStyleMaskTitled)) {
        mask |= NSWindowStyleMaskResizable;
    }
    if (g_origWineWinSetStyleMask) g_origWineWinSetStyleMask(selfObj, _cmd, mask);
    haku_update_wine_window_geometry_state(win);
}

static void (*g_origWineWinSetFeatures)(id, SEL, const void *) = NULL;
static void haku_WineWindow_setWindowFeatures(id selfObj, SEL _cmd, const void *features) {
    if (g_origWineWinSetFeatures) g_origWineWinSetFeatures(selfObj, _cmd, features);
    NSWindow *win = (NSWindow *)selfObj;
    CGSize sz = win.contentView ? win.contentView.bounds.size : NSZeroSize;
    if (sz.width >= 320.0 && sz.height >= 200.0 && (win.styleMask & NSWindowStyleMaskTitled)) {
        if ((win.styleMask & NSWindowStyleMaskResizable) == 0 && g_origWineWinSetStyleMask) {
            g_origWineWinSetStyleMask(selfObj, @selector(setStyleMask:), win.styleMask | NSWindowStyleMaskResizable);
        }
        haku_update_wine_window_geometry_state(win);
    }
}

static BOOL (*g_origWineWinPreventResizing)(id, SEL) = NULL;
static BOOL haku_WineWindow_preventResizing(id selfObj, SEL _cmd) {
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0) {
        return NO;
    }
    return g_origWineWinPreventResizing ? g_origWineWinPreventResizing(selfObj, _cmd) : NO;
}

static void (*g_origWineWinSetMinMax)(id, SEL, CGSize, CGSize) = NULL;
static void haku_WineWindow_setWineMinSize_maxSize(id selfObj, SEL _cmd, CGSize minSz, CGSize maxSz) {
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0) {
        CGSize nat = st.nativeContentSize;
        CGSize allowMin = HakuAspectSize(nat, nat, CGSizeZero);
        CGSize allowMax = NSMakeSize(16384.0, 16384.0);
        if (g_origWineWinSetMinMax) g_origWineWinSetMinMax(selfObj, _cmd, allowMin, allowMax);
        win.contentAspectRatio = nat;
        return;
    }
    if (g_origWineWinSetMinMax) g_origWineWinSetMinMax(selfObj, _cmd, minSz, maxSz);
}

static CGSize (*g_origWineWinWillResize)(id, SEL, id, CGSize) = NULL;
static CGSize haku_WineWindow_windowWillResize_toSize(id selfObj, SEL _cmd, id sender, CGSize frameSize) {
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0 && (win.styleMask & NSWindowStyleMaskFullScreen) == 0) {
        NSRect content = [win contentRectForFrameRect:(NSRect){NSZeroPoint, frameSize}];
        content.size = HakuAspectSize(st.nativeContentSize, win.contentView.bounds.size, content.size);
        return [win frameRectForContentRect:content].size;
    }
    return g_origWineWinWillResize ? g_origWineWinWillResize(selfObj, _cmd, sender, frameSize) : frameSize;
}

static void (*g_origWineWinPostFrameChanged)(id, SEL, CGRect, BOOL, BOOL, BOOL) = NULL;
static void haku_WineWindow_postWindowFrameChanged(id selfObj, SEL _cmd, CGRect frame, BOOL fullscreen, BOOL resizing, BOOL skipSizeMove) {
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st.fullscreenTransition || st.applyingWineFrame) return;
    if (st.hasNativeContentSize) {
        // Wine removes the title bar with the CLASS method and an explicit
        // style. The instance method can still be borderless on Space exit.
        NSWindowStyleMask style = win.styleMask & ~NSWindowStyleMaskFullScreen;
        NSRect visible = [win convertRectToScreen:[win.contentView convertRect:win.contentView.bounds toView:nil]];
        NSRect client = NSMakeRect(NSMinX(visible), NSMaxY(visible) - st.nativeContentSize.height,
                                   st.nativeContentSize.width, st.nativeContentSize.height);
        frame = [[win class] frameRectForContentRect:client styleMask:style];
        fullscreen = NO;
        resizing = NO;
    }
    if (g_origWineWinPostFrameChanged) {
        g_origWineWinPostFrameChanged(selfObj, _cmd, frame, fullscreen, resizing, skipSizeMove);
    }
}

static void (*g_origWineWinDidResize)(id, SEL, id) = NULL;
static void haku_WineWindow_windowDidResize(id selfObj, SEL _cmd, id note) {
    if (g_origWineWinDidResize) g_origWineWinDidResize(selfObj, _cmd, note);
    haku_update_wine_window_geometry_state((NSWindow *)selfObj);
}

static void (*g_origWineWinDidDrawContent)(id, SEL) = NULL;
static void haku_WineWindow_windowDidDrawContent(id selfObj, SEL _cmd) {
    if (g_origWineWinDidDrawContent) g_origWineWinDidDrawContent(selfObj, _cmd);
    NSWindow *win = (NSWindow *)selfObj;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (!st || !st.hasNativeContentSize) {
        haku_update_wine_window_geometry_state(win);
    }
}

static CGPoint (*g_origWineFlippedMouseLocation)(id, SEL, CGPoint) = NULL;

// Wine uses flippedMouseLocation in BOTH directions. AppKit hit tests need
// the physical point, whereas GetCursorPos and Wine's queued input need the
// virtual client point. Scope the conversion to this event on this thread.
typedef struct {
    CGEventRef event;
    CGPoint physical, client;
} HakuPointerEvent;
static _Thread_local HakuPointerEvent g_winePointer;
static void (*g_origMove)(id, SEL, NSEvent *);
static void (*g_origButton)(id, SEL, NSEvent *);
static void (*g_origScroll)(id, SEL, NSEvent *);

static CGPoint haku_event_location(CGEventRef event) {
    if (event && event == g_winePointer.event) return g_winePointer.client;
    return CGEventGetLocation(event);
}
DYLD_INTERPOSE(haku_event_location, CGEventGetLocation);

static bool haku_wine_client_point(id controller, NSWindow *win, CGPoint physical, CGPoint *result) {
    if (!win || !win.visible || !win.contentView) return false;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (!st.isUserResized) return false;
    NSRect content = [win convertRectToScreen:[win.contentView convertRect:win.contentView.bounds toView:nil]];
    CGPoint topLeft = g_origWineFlippedMouseLocation(controller, @selector(flippedMouseLocation:),
                                                    CGPointMake(NSMinX(content), NSMaxY(content)));
    CGRect bounds = (CGRect){topLeft, content.size};
    if (HakuMapClientPoint(physical, bounds, st.nativeContentSize, result)) return true;
    if (!CGRectContainsPoint(bounds, physical)) return false;
    // The left/top bars can overlap the unscaled Wine client on screen.
    // Send an out-of-client coordinate while AppKit keeps the physical point.
    *result = CGPointMake(topLeft.x + st.nativeContentSize.width + 1,
                          topLeft.y + st.nativeContentSize.height + 1);
    return true;
}

static CGPoint haku_WineApplicationController_flippedMouseLocation(id controller, SEL sel, CGPoint point) {
    if (g_winePointer.event) {
        if (CGPointEqualToPoint(point, g_winePointer.client)) point = g_winePointer.physical;
        return g_origWineFlippedMouseLocation(controller, sel, point);
    }
    CGPoint screen = g_origWineFlippedMouseLocation(controller, sel, point);
    CGPoint mapped;
    if ([NSThread isMainThread] && haku_wine_client_point(controller, NSApp.keyWindow ?: NSApp.mainWindow, screen, &mapped))
        return mapped;
    return screen;
}

static void haku_forward_wine_pointer(id controller, SEL sel, NSEvent *event) {
    HakuPointerEvent previous = g_winePointer;
    CGEventRef cg = event.CGEvent;
    HakuPointerEvent current = { .event = cg };
    if (cg && g_origWineFlippedMouseLocation) {
        current.physical = current.client = CGEventGetLocation(cg);
        haku_wine_client_point(controller, event.window ?: NSApp.keyWindow, current.physical, &current.client);
    }
    g_winePointer = current;
    @try {
        if (sel == @selector(handleMouseMove:)) g_origMove(controller, sel, event);
        else if (sel == @selector(handleMouseButton:)) g_origButton(controller, sel, event);
        else g_origScroll(controller, sel, event);
    } @finally {
        g_winePointer = previous;
    }
}

static void haku_handle_wine_pointer(id controller, SEL sel, NSEvent *event) {
    // Wine sees mouseDown before AppKit begins tracking the window border.
    // Sending it immediately can confirm a menu choice in the running game.
    // Leave AppKit's own event dispatch alone. Defer only the Wine copy of
    // a possible resize until we can distinguish it from a normal edge click.
    if (sel == @selector(handleMouseButton:) && [NSThread isMainThread] &&
        (event.type == NSEventTypeLeftMouseDown || event.type == NSEventTypeLeftMouseUp)) {
        NSWindow *win = event.window ?: NSApp.keyWindow;
        HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
        if (event.type == NSEventTypeLeftMouseDown) {
            st.pendingEdgeDown = nil;
            if (event.window && st.hasNativeContentSize &&
                (win.styleMask & NSWindowStyleMaskResizable) &&
                !(win.styleMask & NSWindowStyleMaskFullScreen) &&
                HakuMayStartResize([win convertPointToScreen:event.locationInWindow], win.frame)) {
                st.edgeStartFrame = win.frame;
                st.pendingEdgeDown = event;
                return;
            }
        } else if (st.pendingEdgeDown) {
            NSEvent *down = st.pendingEdgeDown;
            st.pendingEdgeDown = nil;
            if (win.inLiveResize || !NSEqualRects(st.edgeStartFrame, win.frame)) return;
            haku_forward_wine_pointer(controller, sel, down);
        }
    }
    haku_forward_wine_pointer(controller, sel, event);
}

static void haku_record_frame(uint32_t width, uint32_t height);
static void haku_decay_stale_fps_if_needed(void);

static void (*g_origWineContentUpdateLayer)(id, SEL) = NULL;
static void haku_WineContentView_updateLayer(id selfObj, SEL _cmd) {
    if (g_origWineContentUpdateLayer) {
        g_origWineContentUpdateLayer(selfObj, _cmd);
    }
    haku_ensure_attached_if_needed();
    if (!g_shm) return;

    NSView *view = (NSView *)selfObj;
    id contents = view.layer.contents;
    if (!contents || CFGetTypeID((__bridge CFTypeRef)contents) != CGImageGetTypeID()) {
        return;
    }

    CGImageRef cgImg = (__bridge CGImageRef)contents;
    uint32_t w = (uint32_t)CGImageGetWidth(cgImg);
    uint32_t h = (uint32_t)CGImageGetHeight(cgImg);
    if (w < 240 || h < 180) return;

    NSWindow *win = view.window;
    if (!win) {
        return;
    }
    HakuWindowScaleState *st = haku_scale_state_for_window(win, YES);
    if (haku_prefer_gl_frame(st)) return;
    haku_record_frame(w, h);
    haku_update_wine_window_geometry_state(win);

    BOOL upscalingOn = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f);
    BOOL needPresenter = upscalingOn || st.isUserResized;
    if (needPresenter) {
        haku_ensure_presenter_attached_on_main(win, YES);
        if (st.presenterView) {
            [st.presenterView presentCGImage:cgImg];
        }
    } else {
        if (st.presenterView && !st.presenterView.hidden) {
            st.presenterView.hidden = YES;
        }
        CGSize bounds = view.bounds.size;
        CGFloat backing = haku_default_backing_scale(win);
        uint32_t dw = (uint32_t)llround(fmax(bounds.width, 0.0) * backing);
        uint32_t dh = (uint32_t)llround(fmax(bounds.height, 0.0) * backing);
        haku_publish_original_state(st, w, h, dw, dh, false);
    }
}

static void haku_start_presenter_watcher_if_needed(void) {
    if (atomic_exchange_explicit(&g_presenterWatcherStarted, true, memory_order_acq_rel)) return;
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (!timer) return;
    g_presenterWatcherTimer = timer;
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), 150 * NSEC_PER_MSEC, 30 * NSEC_PER_MSEC);
    static uint32_t s_lastMode = 0;
    static float s_lastFactor = 1.0f;
    dispatch_source_set_event_handler(timer, ^{
        if (!g_shm) return;
        haku_decay_stale_fps_if_needed();
        Class wineWinCls = objc_lookUpClass("WineWindow");
        if (wineWinCls) {
            for (NSWindow *w in [NSApp windows]) {
                if (![w isKindOfClass:wineWinCls] || !w.visible || !w.contentView) continue;
                CGSize sz = w.contentView.bounds.size;
                if (sz.width < 320.0 || sz.height < 200.0) continue;
                HakuWindowScaleState *st = haku_scale_state_for_window(w, NO);
                if (!st || !st.hasNativeContentSize) {
                    if ((w.styleMask & NSWindowStyleMaskTitled) && (w.styleMask & NSWindowStyleMaskResizable) == 0 && g_origWineWinSetStyleMask) {
                        g_origWineWinSetStyleMask(w, @selector(setStyleMask:), w.styleMask | NSWindowStyleMaskResizable);
                    }
                    haku_update_wine_window_geometry_state(w);
                }
            }
        }
        uint32_t mode = haku_current_upscale_mode();
        float factor = haku_current_upscale_factor();
        static uint32_t lastRevision;
        uint32_t revision = __atomic_load_n(&g_shm->requestRevision, __ATOMIC_ACQUIRE);
        if (revision != lastRevision || mode != s_lastMode || fabsf(factor - s_lastFactor) > 0.01f) {
            lastRevision = revision;
            s_lastMode = mode;
            s_lastFactor = factor;
            os_unfair_lock_lock(&g_wineWinLock);
            NSArray<NSWindow *> *wins = g_trackedWineWindows ? g_trackedWineWindows.allObjects : @[];
            os_unfair_lock_unlock(&g_wineWinLock);
            for (NSWindow *w in wins) {
                if (!w.visible) continue;
                HakuWindowScaleState *st = haku_scale_state_for_window(w, NO);
                if (!st || !st.hasNativeContentSize) continue;
                BOOL need = (mode != 0 && factor > 1.01f) || st.isUserResized;
                haku_ensure_presenter_attached_on_main(w, need);
                if (need) {
                    haku_present_static_window_frame_if_needed(w, st);
                } else {
                    CGSize bounds = w.contentView ? w.contentView.bounds.size : CGSizeZero;
                    CGFloat backing = haku_default_backing_scale(w);
                    uint32_t srcW = (uint32_t)llround(fmax(st.nativeContentSize.width, 0.0));
                    uint32_t srcH = (uint32_t)llround(fmax(st.nativeContentSize.height, 0.0));
                    uint32_t dw = (uint32_t)llround(fmax(bounds.width, 0.0) * backing);
                    uint32_t dh = (uint32_t)llround(fmax(bounds.height, 0.0) * backing);
                    haku_publish_original_state(st, srcW, srcH, dw, dh, true);
                }
            }
        }
    });
    dispatch_resume(timer);
}

static void haku_swizzle_method(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP orig = method_getImplementation(m);
    if (orig && orig != newImp) {
        *origOut = orig;
        // An inherited implementation belongs to the superclass, not Wine.
        if (!class_addMethod(cls, sel, newImp, method_getTypeEncoding(m)))
            method_setImplementation(m, newImp);
    }
}

static void (*g_origFailEnter)(id, SEL, NSWindow *);
static void (*g_origFailExit)(id, SEL, NSWindow *);

static void haku_WineWindow_fullscreenFailed(id selfObj, SEL sel, NSWindow *win) {
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    st.fullscreenTransition = NO;
    if (sel == @selector(windowDidFailToEnterFullScreen:)) {
        st.beforeFullscreen = NSZeroRect;
        g_origFailEnter(selfObj, sel, win);
    } else {
        g_origFailExit(selfObj, sel, win);
    }
    if (st) haku_update_wine_window_geometry_state(win);
}

static void haku_install_wine_window_hooks_if_available(void) {
    if (atomic_load_explicit(&g_wineWindowHooksInstalled, memory_order_relaxed)) return;
    Class winCls = objc_lookUpClass("WineWindow");
    if (!winCls) return;
    if (atomic_exchange_explicit(&g_wineWindowHooksInstalled, true, memory_order_acq_rel)) return;

    haku_swizzle_method(winCls, @selector(windowDidFailToEnterFullScreen:), (IMP)haku_WineWindow_fullscreenFailed, (IMP *)&g_origFailEnter);
    haku_swizzle_method(winCls, @selector(windowDidFailToExitFullScreen:), (IMP)haku_WineWindow_fullscreenFailed, (IMP *)&g_origFailExit);
    haku_swizzle_method(winCls, @selector(wine_fractionalFrame), (IMP)haku_WineWindow_fractionalFrame, (IMP *)&g_origFractionalFrame);
    haku_swizzle_method(winCls, @selector(setFrameFromWine:), (IMP)haku_WineWindow_setFrameFromWine, (IMP *)&g_origWineWinSetFrameFromWine);
    haku_swizzle_method(winCls, @selector(setStyleMask:), (IMP)haku_WineWindow_setStyleMask, (IMP *)&g_origWineWinSetStyleMask);
    haku_swizzle_method(winCls, @selector(setWindowFeatures:), (IMP)haku_WineWindow_setWindowFeatures, (IMP *)&g_origWineWinSetFeatures);
    haku_swizzle_method(winCls, @selector(preventResizing), (IMP)haku_WineWindow_preventResizing, (IMP *)&g_origWineWinPreventResizing);
    haku_swizzle_method(winCls, @selector(setWineMinSize:maxSize:), (IMP)haku_WineWindow_setWineMinSize_maxSize, (IMP *)&g_origWineWinSetMinMax);
    haku_swizzle_method(winCls, @selector(windowWillResize:toSize:), (IMP)haku_WineWindow_windowWillResize_toSize, (IMP *)&g_origWineWinWillResize);
    haku_swizzle_method(winCls, @selector(postWindowFrameChanged:fullscreen:resizing:skipSizeMove:), (IMP)haku_WineWindow_postWindowFrameChanged, (IMP *)&g_origWineWinPostFrameChanged);
    haku_swizzle_method(winCls, @selector(windowDidResize:), (IMP)haku_WineWindow_windowDidResize, (IMP *)&g_origWineWinDidResize);
    haku_swizzle_method(winCls, @selector(windowDidDrawContent), (IMP)haku_WineWindow_windowDidDrawContent, (IMP *)&g_origWineWinDidDrawContent);

    Class appCtrlCls = objc_lookUpClass("WineApplicationController");
    if (appCtrlCls) {
        haku_swizzle_method(appCtrlCls, @selector(handleMouseMove:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origMove);
        haku_swizzle_method(appCtrlCls, @selector(handleMouseButton:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origButton);
        haku_swizzle_method(appCtrlCls, @selector(handleScrollWheel:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origScroll);
        haku_swizzle_method(appCtrlCls, @selector(flippedMouseLocation:), (IMP)haku_WineApplicationController_flippedMouseLocation, (IMP *)&g_origWineFlippedMouseLocation);
    }

    Class cvCls = objc_lookUpClass("WineContentView");
    if (cvCls) {
        haku_swizzle_method(cvCls, @selector(updateLayer), (IMP)haku_WineContentView_updateLayer, (IMP *)&g_origWineContentUpdateLayer);
    }

    // During a Space transition Wine can report a borderless frame as a
    // decorated one. Do not adopt that transient size as a new game mode.
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName change in @[NSWindowDidChangeScreenNotification,
                                         NSWindowDidChangeScreenProfileNotification]) {
        [center addObserverForName:change object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSWindow *window = note.object;
            HakuWindowScaleState *st = haku_scale_state_for_window(window, NO);
            CGFloat backing = haku_default_backing_scale(window);
            if (st) st.lastBackingScale = backing;
            HakuMetalPresenterView *view = st.presenterView;
            [view syncViewportLogicalSize:window.contentView.bounds.size backingScale:backing];
            if (st && haku_current_upscale_mode() == 0 && st.hasNativeContentSize) {
                CGSize bounds = window.contentView ? window.contentView.bounds.size : CGSizeZero;
                uint32_t srcW = (uint32_t)llround(fmax(st.nativeContentSize.width, 0.0));
                uint32_t srcH = (uint32_t)llround(fmax(st.nativeContentSize.height, 0.0));
                uint32_t dw = (uint32_t)llround(fmax(bounds.width, 0.0) * backing);
                uint32_t dh = (uint32_t)llround(fmax(bounds.height, 0.0) * backing);
                haku_publish_original_state(st, srcW, srcH, dw, dh, true);
            }
        }];
    }
    [center addObserverForName:NSWindowWillEnterFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        NSWindow *win = n.object;
        HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
        if (!st.hasNativeContentSize) return;
        st.beforeFullscreen = win.frame;
        st.fullscreenTransition = YES;
    }];
    [center addObserverForName:NSWindowWillExitFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        haku_scale_state_for_window(n.object, NO).fullscreenTransition = YES;
    }];
    for (NSNotificationName name in @[NSWindowDidEnterFullScreenNotification, NSWindowDidExitFullScreenNotification]) {
        [center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *n) {
            NSWindow *win = n.object;
            HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
            if (!st.fullscreenTransition) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!(win.styleMask & NSWindowStyleMaskFullScreen) && !NSIsEmptyRect(st.beforeFullscreen)) {
                    [win setFrame:st.beforeFullscreen display:YES];
                    st.beforeFullscreen = NSZeroRect;
                }
                st.fullscreenTransition = NO;
                haku_update_wine_window_geometry_state(win);
                if (g_origWineWinPostFrameChanged) {
                    haku_WineWindow_postWindowFrameChanged(win,
                        @selector(postWindowFrameChanged:fullscreen:resizing:skipSizeMove:),
                        win.frame, NO, NO, YES);
                }
            });
        }];
    }
    haku_start_presenter_watcher_if_needed();
}

/* ========================================================================= */
/* 4. OpenGL -> Zero-Copy IOSurface -> HakuMetalPresenter + VSync Unlock     */
/* ========================================================================= */

static os_unfair_lock g_fpsLock = OS_UNFAIR_LOCK_INIT;
static uint64_t g_fpsWindowStartNs = 0;
static uint32_t g_fpsWindowFrames = 0;

#define HAKU_MAX_GL_CTXS 16
typedef struct {
    CGLContextObj ctx;
    GLint origSwapInterval;
    int lastSwapOverride;   /* -1 unknown, 0 forced-unsynced, 1 restored */
    int lastSurfaceOrder;   /* +1 above layer (native), -1 below layer (metal presenter) */
    bool active;
    bool ownsBacking;
    IOSurfaceRef ioSurface;
    CGLShareGroupObj ioGroup;
    GLuint ioTex;
    GLint ioW;
    GLint ioH;
} HakuGLCtxSlot;

static HakuGLCtxSlot g_glCtxSlots[HAKU_MAX_GL_CTXS];
static HakuSurfaceGate *g_surfaceGates[HAKU_MAX_GL_CTXS];
static os_unfair_lock g_glLock = OS_UNFAIR_LOCK_INIT;

static HakuGLCtxSlot *haku_find_or_alloc_gl_slot_locked(CGLContextObj ctx) {
    HakuGLCtxSlot *freeSlot = NULL;
    for (int i = 0; i < HAKU_MAX_GL_CTXS; i++) {
        if (g_glCtxSlots[i].active && g_glCtxSlots[i].ctx == ctx) {
            return &g_glCtxSlots[i];
        }
        if (!g_glCtxSlots[i].active && !freeSlot) {
            freeSlot = &g_glCtxSlots[i];
        }
    }
    if (freeSlot) {
        memset(freeSlot, 0, sizeof(*freeSlot));
        freeSlot->ctx = ctx;
        freeSlot->origSwapInterval = 1;
        freeSlot->lastSwapOverride = -1;
        freeSlot->lastSurfaceOrder = 1;
        freeSlot->active = true;
        return freeSlot;
    }
    return NULL;
}

typedef struct {
    bool ok;
    void (*activeTexture)(GLenum);
    void (*bindFramebuffer)(GLenum, GLuint);
} HakuMinimalGLProcs;

static HakuMinimalGLProcs g_minGL = {0};

static bool haku_ensure_min_gl_procs(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        g_minGL.activeTexture = dlsym(RTLD_DEFAULT, "glActiveTexture");
        g_minGL.bindFramebuffer = dlsym(RTLD_DEFAULT, "glBindFramebuffer");
        g_minGL.ok = g_minGL.activeTexture && g_minGL.bindFramebuffer;
    });
    return g_minGL.ok;
}

static IOSurfaceRef haku_create_bgra_iosurface(GLint w, GLint h) {
    size_t bytesPerRow = IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, (size_t)w * 4u);
    size_t allocSize = IOSurfaceAlignProperty(kIOSurfaceAllocSize, bytesPerRow * (size_t)h);
    NSDictionary *props = @{
        (__bridge NSString *)kIOSurfaceWidth: @(w),
        (__bridge NSString *)kIOSurfaceHeight: @(h),
        (__bridge NSString *)kIOSurfaceBytesPerElement: @4,
        (__bridge NSString *)kIOSurfaceBytesPerRow: @(bytesPerRow),
        (__bridge NSString *)kIOSurfaceAllocSize: @(allocSize),
        (__bridge NSString *)kIOSurfacePixelFormat: @((uint32_t)'BGRA')
    };
    return IOSurfaceCreate((__bridge CFDictionaryRef)props);
}

static NSWindow *haku_find_window_for_cgl_context(CGLContextObj ctx) {
    NSWindow *found = nil;
    os_unfair_lock_lock(&g_wineWinLock);
    if (g_trackedWineWindows) {
        for (NSWindow *w in g_trackedWineWindows) {
            HakuWindowScaleState *st = objc_getAssociatedObject(w, kHakuWindowScaleKey);
            if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0) {
                found = w;
                break;
            }
        }
    }
    os_unfair_lock_unlock(&g_wineWinLock);
    (void)ctx;
    return found;
}

static void haku_gl_present_to_metal_if_needed(CGLContextObj ctx, bool isSwapBuffers) {
    if (!g_shm || !ctx) return;
    if (CGLGetCurrentContext() != ctx) return;

    NSWindow *gameWin = haku_find_window_for_cgl_context(ctx);
    HakuWindowScaleState *winState = gameWin ? haku_scale_state_for_window(gameWin, NO) : nil;
    bool upscalingOn = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f);
    if (winState.applyingWineFrame) return;
    bool resizedOn = (winState && winState.isUserResized);
    bool needPresenter = upscalingOn || resizedOn;

    // Undo only our own backing override, never Wine's Retina configuration.
    os_unfair_lock_lock(&g_glLock);
    HakuGLCtxSlot *binding = haku_find_or_alloc_gl_slot_locked(ctx);
    bool releaseBacking = binding && binding->ownsBacking &&
        (!resizedOn || binding->ioW != llround(winState.nativeContentSize.width) ||
                       binding->ioH != llround(winState.nativeContentSize.height));
    if (releaseBacking) binding->ownsBacking = false;
    os_unfair_lock_unlock(&g_glLock);
    if (releaseBacking) CGLDisable(ctx, kCGLCESurfaceBackingSize);

    if (!needPresenter) {
        os_unfair_lock_lock(&g_glLock);
        HakuGLCtxSlot *slot = haku_find_or_alloc_gl_slot_locked(ctx);
        int prevOrder = slot ? slot->lastSurfaceOrder : 1;
        if (slot && prevOrder != 1) {
            slot->lastSurfaceOrder = 1;
        }
        os_unfair_lock_unlock(&g_glLock);

        if (prevOrder != 1) {
            GLint above = 1;
            CGLSetParameter(ctx, kCGLCPSurfaceOrder, &above);
        }
        if (winState.presenterView && (releaseBacking || prevOrder != 1)) {
            haku_ensure_presenter_attached_on_main(gameWin, NO);
        }
        CGSize nativeSz = winState ? winState.nativeContentSize : CGSizeZero;
        CGFloat backing = (winState && winState.lastBackingScale > 0.0) ? winState.lastBackingScale : haku_default_backing_scale(gameWin);
        uint32_t srcW = (uint32_t)llround(fmax(nativeSz.width, 0.0));
        uint32_t srcH = (uint32_t)llround(fmax(nativeSz.height, 0.0));
        uint32_t dw = (uint32_t)llround(fmax(nativeSz.width, 0.0) * backing);
        uint32_t dh = (uint32_t)llround(fmax(nativeSz.height, 0.0) * backing);
        haku_publish_original_state(winState, srcW, srcH, dw, dh, false);
        return;
    }

    if (!gameWin || !haku_ensure_min_gl_procs()) return;

    GLint drawFBO = 0;
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &drawFBO);
    if (drawFBO != 0) return;

    GLenum readSrc = GL_BACK;
    if (!isSwapBuffers) {
        GLint drawBuf = GL_BACK;
        glGetIntegerv(GL_DRAW_BUFFER, &drawBuf);
        if (drawBuf != GL_FRONT && drawBuf != GL_FRONT_LEFT && drawBuf != GL_FRONT_AND_BACK) {
            return;
        }
        readSrc = GL_FRONT;
    }

    // WineD3D can leave the viewport from a previous pass (544x416 on a
    // 640x480 client). Only an enabled CGL backing size overrides the client.
    CGSize native = winState.nativeContentSize;
    GLint dims[2] = {(GLint)llround(native.width), (GLint)llround(native.height)};
    GLint backingEnabled = 0;
    if (CGLIsEnabled(ctx, kCGLCESurfaceBackingSize, &backingEnabled) == kCGLNoError && backingEnabled) {
        GLint backing[2] = {0};
        if (CGLGetParameter(ctx, kCGLCPSurfaceBackingSize, backing) == kCGLNoError &&
            backing[0] > 0 && backing[1] > 0) {
            dims[0] = backing[0];
            dims[1] = backing[1];
        }
    }
    if (resizedOn && !backingEnabled && binding) {
        if (CGLSetParameter(ctx, kCGLCPSurfaceBackingSize, dims) != kCGLNoError ||
            CGLEnable(ctx, kCGLCESurfaceBackingSize) != kCGLNoError) return;
        os_unfair_lock_lock(&g_glLock);
        binding->ownsBacking = true;
        os_unfair_lock_unlock(&g_glLock);
    }
    if (haku_render_debug()) {
        static _Thread_local unsigned count;
        if ((count++ % 120) == 0) {
            GLint v[4], r=0, on=0;
            glGetIntegerv(GL_VIEWPORT,v);
            glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING,&r);
            CGLIsEnabled(ctx,kCGLCESurfaceBackingSize,&on);
            fprintf(stderr,"GL ctx=%p swap=%d backing=%dx%d enabled=%d vp=%d,%d %dx%d read=%d native=%.1fx%.1f\n",ctx,isSwapBuffers,dims[0],dims[1],on,v[0],v[1],v[2],v[3],r,winState.nativeContentSize.width,winState.nativeContentSize.height);
        }
    }
    if (dims[0] < 240 || dims[1] < 180) return;

    os_unfair_lock_lock(&g_glLock);
    HakuGLCtxSlot *slot = haku_find_or_alloc_gl_slot_locked(ctx);
    if (!slot) {
        os_unfair_lock_unlock(&g_glLock);
        return;
    }
    // Wine can recreate a context during the startup resolution switch.
    // A GLuint is only meaningful within its original share group. Never
    // delete an old name in a new namespace, even if the CGL pointer matches.
    CGLShareGroupObj group = CGLGetShareGroup(ctx);
    if (slot->ioTex && (slot->ioGroup != group || !glIsTexture(slot->ioTex))) {
        slot->ioTex = 0;
        slot->lastSurfaceOrder = 0;
        if (haku_render_debug()) fprintf(stderr, "GL capture texture expired, rebuilding binding\n");
    }
    slot->ioGroup = group;
    if (slot->ioSurface && (slot->ioW != dims[0] || slot->ioH != dims[1])) {
        if (slot->ioTex) {
            glDeleteTextures(1, &slot->ioTex);
            slot->ioTex = 0;
        }
        CFRelease(slot->ioSurface);
        slot->ioSurface = NULL;
        slot->ioW = 0;
        slot->ioH = 0;
    }
    if (!slot->ioSurface) {
        slot->ioSurface = haku_create_bgra_iosurface(dims[0], dims[1]);
        slot->ioW = dims[0];
        slot->ioH = dims[1];
    }
    if (!slot->ioSurface) {
        os_unfair_lock_unlock(&g_glLock);
        return;
    }
    NSUInteger slotIndex = slot - g_glCtxSlots;
    if (!g_surfaceGates[slotIndex]) g_surfaceGates[slotIndex] = [HakuSurfaceGate new];
    HakuSurfaceGate *gate = g_surfaceGates[slotIndex];
    IOSurfaceRef surf = (IOSurfaceRef)CFRetain(slot->ioSurface);
    GLuint tex = slot->ioTex;
    GLint texW = slot->ioW, texH = slot->ioH;
    bool needBindIOSurface = (tex == 0);
    if (needBindIOSurface) {
        glGenTextures(1, &tex);
        slot->ioTex = tex;
    }
    int prevOrder = slot->lastSurfaceOrder;

    os_unfair_lock_unlock(&g_glLock);

    /* Save minimal GL state */
    GLint origActiveTex = GL_TEXTURE0, origRectTex = 0, origReadBuf = GL_BACK;
    glGetIntegerv(GL_ACTIVE_TEXTURE, &origActiveTex);
    g_minGL.activeTexture(GL_TEXTURE0);
    glGetIntegerv(GL_TEXTURE_BINDING_RECTANGLE, &origRectTex);

    glBindTexture(GL_TEXTURE_RECTANGLE, tex);
    // A reused name may already refer to a different target or have lost
    // its storage. Do not copy to it or report a black surface as successful.
    GLint bound = 0, width = 0, height = 0;
    glGetIntegerv(GL_TEXTURE_BINDING_RECTANGLE, &bound);
    bool valid = tex && (GLuint)bound == tex;
    if (valid && needBindIOSurface) {
        glTexParameteri(GL_TEXTURE_RECTANGLE, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_RECTANGLE, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        valid = CGLTexImageIOSurface2D(ctx, GL_TEXTURE_RECTANGLE, GL_RGBA,
            texW, texH, GL_BGRA, GL_UNSIGNED_INT_8_8_8_8_REV, surf, 0) == kCGLNoError;
    }
    if (valid) {
        glGetTexLevelParameteriv(GL_TEXTURE_RECTANGLE, 0, GL_TEXTURE_WIDTH, &width);
        glGetTexLevelParameteriv(GL_TEXTURE_RECTANGLE, 0, GL_TEXTURE_HEIGHT, &height);
        valid = width == texW && height == texH;
    }
    if (!valid) {
        glBindTexture(GL_TEXTURE_RECTANGLE, (GLuint)origRectTex);
        g_minGL.activeTexture((GLenum)origActiveTex);
        if (needBindIOSurface && tex) glDeleteTextures(1, &tex);
        if (haku_render_debug()) fprintf(stderr, "GL capture binding invalid, retry next frame\n");
        os_unfair_lock_lock(&g_glLock);
        slot->ioTex = 0;
        os_unfair_lock_unlock(&g_glLock);
        CFRelease(surf);
        return;
    }

    // READ and DRAW bindings are independent after glBlitFramebuffer.
    // GL_FRONT/GL_BACK are illegal on WineD3D's intermediate read FBO.
    GLint readFBO = 0;
    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &readFBO);
    if (readFBO) g_minGL.bindFramebuffer(GL_READ_FRAMEBUFFER, 0);
    glGetIntegerv(GL_READ_BUFFER, &origReadBuf);
    glReadBuffer(readSrc);
    // Never overwrite the IOSurface until its last Metal reader is done.
    [gate lock];
    haku_wait_for_reader(gate);
    glCopyTexSubImage2D(GL_TEXTURE_RECTANGLE, 0, 0, 0, 0, 0, texW, texH);

    /* Ensure the GL copy hits the shared IOSurface before Metal reads it */
    g_inGLPresent += 1;
    glFinish();
    g_inGLPresent -= 1;

    /* Restore all GL state */
    glReadBuffer((GLenum)origReadBuf);
    if (readFBO) g_minGL.bindFramebuffer(GL_READ_FRAMEBUFFER, (GLuint)readFBO);
    glBindTexture(GL_TEXTURE_RECTANGLE, (GLuint)origRectTex);
    g_minGL.activeTexture((GLenum)origActiveTex);
    winState.lastGLFrameNS = haku_real_continuous_ns();
    if (!winState.presenterView) haku_ensure_presenter_attached_on_main(gameWin, YES);
    HakuMetalPresenterView *pv = winState ? winState.presenterView : nil;
    if (pv) {
        BOOL ok = [pv presentIOSurface:surf srcWidth:(uint32_t)texW srcHeight:(uint32_t)texH flippedY:YES gate:gate allowOverlap:prevOrder == -1];
        int order = ok ? -1 : 1;
        if (order != prevOrder && CGLSetParameter(ctx, kCGLCPSurfaceOrder, &order) == kCGLNoError) {
            os_unfair_lock_lock(&g_glLock);
            slot->lastSurfaceOrder = order;
            os_unfair_lock_unlock(&g_glLock);
        }
    }
    [gate unlock];
    CFRelease(surf);
}

static CGLError haku_CGLSetParameter(CGLContextObj ctx, CGLContextParameter pname, const GLint *params) {
    if (haku_render_enabled() && ctx && pname == kCGLCPSwapInterval && params) {
        os_unfair_lock_lock(&g_glLock);
        HakuGLCtxSlot *slot = haku_find_or_alloc_gl_slot_locked(ctx);
        if (slot) {
            slot->origSwapInterval = *params;
            slot->lastSwapOverride = -1;
        }
        os_unfair_lock_unlock(&g_glLock);
        if (g_shm && haku_current_speed() > 1.05f && *params != 0) {
            GLint zero = 0;
            return CGLSetParameter(ctx, pname, &zero);
        }
    }
    return CGLSetParameter(ctx, pname, params);
}
DYLD_INTERPOSE(haku_CGLSetParameter, CGLSetParameter);

static void haku_record_frame(uint32_t width, uint32_t height) {
    haku_ensure_attached_if_needed();
    if (!g_shm) return;
    uint32_t flags = __atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED);
    if ((flags & HAKU_FLAG_ENABLE_RENDER) == 0) return;

    haku_try_install_ksd_shadow();
    haku_sync_output_unit_volumes_if_needed(false);
    if (__builtin_expect(!atomic_load_explicit(&g_metalHookInstalled, memory_order_relaxed), 0)) {
        if (!atomic_exchange_explicit(&g_metalHookInstalled, true, memory_order_acq_rel)) {
            haku_install_metal_layer_hook();
        }
    }
    if (__builtin_expect(!atomic_load_explicit(&g_nsglHookInstalled, memory_order_relaxed), 0)) {
        if (objc_lookUpClass("NSOpenGLContext") &&
            !atomic_exchange_explicit(&g_nsglHookInstalled, true, memory_order_acq_rel)) {
            haku_install_nsgl_hook();
        }
    }
    haku_install_wine_window_hooks_if_available();

    uint64_t nowNs = haku_real_continuous_ns();
    __atomic_fetch_add(&g_shm->frameCount, 1ULL, __ATOMIC_RELAXED);
    __atomic_store_n(&g_shm->lastFrameTimeNs, nowNs, __ATOMIC_RELAXED);
    __atomic_store_n(&g_shm->lastHeartbeatNs, nowNs, __ATOMIC_RELAXED);
    if (width > 0 && height > 0) {
        __atomic_store_n(&g_shm->renderWidth, width, __ATOMIC_RELAXED);
        __atomic_store_n(&g_shm->renderHeight, height, __ATOMIC_RELAXED);
    }

    os_unfair_lock_lock(&g_fpsLock);
    if (g_fpsWindowStartNs == 0) {
        g_fpsWindowStartNs = nowNs;
        g_fpsWindowFrames = 1;
    } else {
        g_fpsWindowFrames += 1;
        uint64_t elapsed = (nowNs >= g_fpsWindowStartNs) ? (nowNs - g_fpsWindowStartNs) : 0ULL;
        if (elapsed >= 500000000ULL) { /* 500ms rolling window */
            float fps = (float)((double)g_fpsWindowFrames * 1e9 / (double)elapsed);
            __atomic_store(&g_shm->measuredFPS, &fps, __ATOMIC_RELAXED);
            g_fpsWindowStartNs = nowNs;
            g_fpsWindowFrames = 0;
        }
    }
    os_unfair_lock_unlock(&g_fpsLock);
}

static void haku_decay_stale_fps_if_needed(void) {
    if (!g_shm) return;
    uint64_t nowNs = haku_real_continuous_ns();
    __atomic_store_n(&g_shm->lastHeartbeatNs, nowNs, __ATOMIC_RELAXED);
    uint64_t lastNs = __atomic_load_n(&g_shm->lastFrameTimeNs, __ATOMIC_RELAXED);
    if (lastNs > 0 && nowNs > lastNs && (nowNs - lastNs) > 1500000000ULL) {
        os_unfair_lock_lock(&g_fpsLock);
        uint64_t rechecked = __atomic_load_n(&g_shm->lastFrameTimeNs, __ATOMIC_RELAXED);
        if (rechecked > 0 && nowNs > rechecked && (nowNs - rechecked) > 1500000000ULL) {
            g_fpsWindowStartNs = 0;
            g_fpsWindowFrames = 0;
            float zero = 0.0f;
            __atomic_store(&g_shm->measuredFPS, &zero, __ATOMIC_RELAXED);
        }
        os_unfair_lock_unlock(&g_fpsLock);
    }
}

static void haku_apply_gl_vsync_override(CGLContextObj ctx) {
    if (!g_shm || !ctx) return;
    float speed = haku_current_speed();
    int desiredMode = (speed > 1.05f) ? 0 : 1;
    bool needUpdate = false;
    GLint targetVal = 0;

    os_unfair_lock_lock(&g_glLock);
    HakuGLCtxSlot *slot = haku_find_or_alloc_gl_slot_locked(ctx);
    if (slot && slot->lastSwapOverride != desiredMode) {
        slot->lastSwapOverride = desiredMode;
        targetVal = (desiredMode == 0) ? 0 : slot->origSwapInterval;
        needUpdate = true;
    }
    os_unfair_lock_unlock(&g_glLock);

    if (needUpdate) {
        CGLSetParameter(ctx, kCGLCPSwapInterval, &targetVal);
    }
}

static void haku_record_gl_viewport_frame(CGLContextObj ctx, bool recordEvenIfSmall) {
    GLint vp[4] = {0, 0, 0, 0};
    CGLContextObj prev = CGLGetCurrentContext();
    if (ctx && prev == ctx) {
        glGetIntegerv(GL_VIEWPORT, vp);
    }
    NSWindow *win = ctx ? haku_find_window_for_cgl_context(ctx) : nil;
    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
    if (st.hasNativeContentSize && !st.applyingWineFrame) {
        CGSize native = st.nativeContentSize;
        haku_record_frame((uint32_t)llround(native.width), (uint32_t)llround(native.height));
    } else if (vp[2] >= 200 && vp[3] >= 150) {
        haku_record_frame((uint32_t)vp[2], (uint32_t)vp[3]);
    } else if (recordEvenIfSmall) {
        haku_record_frame(0, 0);
    }
}

static CGLError haku_CGLFlushDrawable(CGLContextObj ctx) {
    haku_ensure_attached_if_needed();
    if (g_inGLPresent || !haku_render_enabled()) return CGLFlushDrawable(ctx);
    haku_apply_gl_vsync_override(ctx);
    haku_record_gl_viewport_frame(ctx, true);
    haku_gl_present_to_metal_if_needed(ctx, true);
    g_inGLPresent += 1;
    CGLError err = CGLFlushDrawable(ctx);
    g_inGLPresent -= 1;
    return err;
}
DYLD_INTERPOSE(haku_CGLFlushDrawable, CGLFlushDrawable);

static void haku_glFlush(void) {
    haku_ensure_attached_if_needed();
    if (!haku_render_enabled()) { glFlush(); return; }
    if (g_shm && __builtin_expect(!atomic_load_explicit(&g_nsglHookInstalled, memory_order_relaxed), 0)) {
        if (objc_lookUpClass("NSOpenGLContext") &&
            !atomic_exchange_explicit(&g_nsglHookInstalled, true, memory_order_acq_rel)) {
            haku_install_nsgl_hook();
        }
    }
    if (g_shm && g_inGLPresent == 0) {
        CGLContextObj ctx = CGLGetCurrentContext();
        haku_apply_gl_vsync_override(ctx);
        haku_record_gl_viewport_frame(ctx, false);
        haku_gl_present_to_metal_if_needed(ctx, false);
    }
    glFlush();
}
DYLD_INTERPOSE(haku_glFlush, glFlush);

static void (*g_origNSOpenGLFlushBuffer)(id, SEL) = NULL;
static void haku_NSOpenGLContext_flushBuffer(id selfObj, SEL _cmd) {
    haku_ensure_attached_if_needed();
    if (haku_render_enabled() && !g_inGLPresent) {
        CGLContextObj ctx = ((CGLContextObj (*)(id, SEL))objc_msgSend)(selfObj, @selector(CGLContextObj));
        if (!ctx) ctx = CGLGetCurrentContext();
        haku_apply_gl_vsync_override(ctx);
        haku_record_gl_viewport_frame(ctx, true);
        haku_gl_present_to_metal_if_needed(ctx, true);
    }
    g_inGLPresent += 1;
    if (g_origNSOpenGLFlushBuffer) {
        g_origNSOpenGLFlushBuffer(selfObj, _cmd);
    }
    g_inGLPresent -= 1;
}

static void haku_install_nsgl_hook(void) {
    Class cls = objc_lookUpClass("NSOpenGLContext");
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, @selector(flushBuffer));
    if (!m) return;
    g_origNSOpenGLFlushBuffer = (void (*)(id, SEL))method_getImplementation(m);
    method_setImplementation(m, (IMP)haku_NSOpenGLContext_flushBuffer);
}

static void haku_CGContextDrawImage(CGContextRef c, CGRect rect, CGImageRef image) {
    if (image) {
        size_t w = CGImageGetWidth(image);
        size_t h = CGImageGetHeight(image);
        if (w >= 240 && h >= 180) {
            haku_record_frame((uint32_t)w, (uint32_t)h);
        }
    }
    CGContextDrawImage(c, rect, image);
}
DYLD_INTERPOSE(haku_CGContextDrawImage, CGContextDrawImage);

/* ========================================================================= */
/* 5. Native Metal Game Hook (DXMT / EasyRPG / mkxp-z / krkrsdl2 / Ruffle)   */
/* ========================================================================= */

static void (*g_origPresentDrawable)(id, SEL, id) = NULL;
static void haku_MTLCommandBuffer_presentDrawable(id selfObj, SEL _cmd, id drawable) {
    // A final drawable does not contain the game's pre-scale input. Never copy
    // it back onto itself or report a same-size EASU pass as enhancement.
    if (haku_render_enabled() && [drawable conformsToProtocol:@protocol(CAMetalDrawable)]) {
        id<CAMetalDrawable> frame = drawable;
        if (![frame.layer.delegate isKindOfClass:HakuMetalPresenterView.class] &&
            frame.texture.width >= 240 && frame.texture.height >= 180) {
            uint32_t rev = __atomic_load_n(&g_shm->requestRevision, __ATOMIC_ACQUIRE);
            haku_publish_frame(rev, 0, HakuFinalOnly, 0, 0, 0, 0,
                               (uint32_t)frame.texture.width, (uint32_t)frame.texture.height, 0);
        }
    }
    if (g_origPresentDrawable) {
        g_origPresentDrawable(selfObj, _cmd, drawable);
    }
}

static void haku_maybe_install_metal_cmdbuf_hook(id<MTLDevice> dev) {
    if (!dev) return;
    if (atomic_load_explicit(&g_metalCmdBufHookInstalled, memory_order_relaxed)) return;
    if (atomic_exchange_explicit(&g_metalCmdBufHookInstalled, true, memory_order_acq_rel)) return;
    id<MTLCommandQueue> q = [dev newCommandQueue];
    id<MTLCommandBuffer> cb = [q commandBuffer];
    if (!cb) return;
    Class cls = [cb class];
    Method m = class_getInstanceMethod(cls, @selector(presentDrawable:));
    if (!m) return;
    g_origPresentDrawable = (void (*)(id, SEL, id))method_getImplementation(m);
    method_setImplementation(m, (IMP)haku_MTLCommandBuffer_presentDrawable);
}

static id (*g_origNextDrawable)(id, SEL) = NULL;
static id haku_CAMetalLayer_nextDrawable(id selfObj, SEL _cmd) {
    CAMetalLayer *layer = (CAMetalLayer *)selfObj;
    /* Ignore our own presenter CAMetalLayer */
    if ([layer.delegate isKindOfClass:[HakuMetalPresenterView class]]) {
        return g_origNextDrawable ? g_origNextDrawable(selfObj, _cmd) : nil;
    }

    if (g_shm) {
        BOOL desiredSync = (haku_current_speed() <= 1.05f) ? YES : NO;
        if ([layer respondsToSelector:@selector(displaySyncEnabled)] &&
            [layer respondsToSelector:@selector(setDisplaySyncEnabled:)] &&
            layer.displaySyncEnabled != desiredSync) {
            layer.displaySyncEnabled = desiredSync;
        }
        if (layer.device) {
            haku_maybe_install_metal_cmdbuf_hook(layer.device);
        }
    }
    id drawable = g_origNextDrawable ? g_origNextDrawable(selfObj, _cmd) : nil;
    if (drawable) {
        CGSize sz = layer.drawableSize;
        if (sz.width >= 200 && sz.height >= 150) {
            haku_record_frame((uint32_t)sz.width, (uint32_t)sz.height);
        } else {
            haku_record_frame(0, 0);
        }
    }
    return drawable;
}

static void haku_install_metal_layer_hook(void) {
    Class cls = objc_lookUpClass("CAMetalLayer");
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, @selector(nextDrawable));
    if (!m) return;
    g_origNextDrawable = (id (*)(id, SEL))method_getImplementation(m);
    method_setImplementation(m, (IMP)haku_CAMetalLayer_nextDrawable);
}

/* ========================================================================= */
/* 6. Constructor: Receive (argc, argv, envp) directly (works in preloader!) */
/* ========================================================================= */

__attribute__((constructor))
static void haku_companion_init(int argc, const char **argv, const char **envp) {
    haku_ensure_timebase();
    haku_try_attach_shm(argc, argv, envp);
    if (!haku_render_enabled()) {
        atomic_store_explicit(&g_constructorRan, true, memory_order_release);
        return;
    }
    if (g_shm && !atomic_exchange_explicit(&g_metalHookInstalled, true, memory_order_acq_rel)) {
        haku_install_metal_layer_hook();
    }
    if (g_shm && objc_lookUpClass("NSOpenGLContext") &&
        !atomic_exchange_explicit(&g_nsglHookInstalled, true, memory_order_acq_rel)) {
        haku_install_nsgl_hook();
    }
    if (g_shm) {
        haku_install_wine_window_hooks_if_available();
    }
    atomic_store_explicit(&g_constructorRan, true, memory_order_release);
}
