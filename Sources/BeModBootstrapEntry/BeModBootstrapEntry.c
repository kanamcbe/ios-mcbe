#include "BeModBootstrapEntry.h"
#include "BeModHostBridge.h"

#if defined(__APPLE__)
#include <os/log.h>
#include <TargetConditionals.h>
#else
#include <stdio.h>
#endif

static volatile int32_t bemod_image_loaded = 0;
static volatile int32_t bemod_initialized = 0;

#if defined(__APPLE__) && TARGET_OS_IOS
extern void BeModInstallMinecraftUIKitHook(void);
#endif

__attribute__((constructor))
static void bemod_image_constructor(void) {
    __atomic_store_n(&bemod_image_loaded, 1, __ATOMIC_RELEASE);
#if defined(__APPLE__)
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] native image constructor executed");
#if TARGET_OS_IOS
    BeModInstallMinecraftUIKitHook();
#endif
#else
    (void)fprintf(stderr, "[BeMod] native image constructor executed\n");
#endif
}

int32_t BeModBootstrapLinkAnchor(void) {
    return __atomic_load_n(&bemod_image_loaded, __ATOMIC_ACQUIRE);
}

int32_t BeModBootstrapInitialize(void) {
    if (!BeModBootstrapLinkAnchor()) {
        return 0;
    }
    __atomic_store_n(&bemod_initialized, 1, __ATOMIC_RELEASE);
#if defined(__APPLE__)
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] standalone bootstrap initialized");
#endif
    return 1;
}

int32_t BeModBootstrapGetStatus(void) {
    if (!BeModBootstrapLinkAnchor()) {
        return BeModBootstrapStatusNotLoaded;
    }
    return __atomic_load_n(&bemod_initialized, __ATOMIC_ACQUIRE)
        ? BeModBootstrapStatusInitialized
        : BeModBootstrapStatusLoaded;
}

const char *BeModBootstrapGetVersion(void) {
    return "0.1.0";
}
