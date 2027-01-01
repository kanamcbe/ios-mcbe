#include "BeModBootstrapEntry.h"

#if defined(__APPLE__)
#include <os/log.h>
#else
#include <stdio.h>
#endif

static volatile int32_t bemod_image_loaded = 0;

__attribute__((constructor))
static void bemod_image_constructor(void) {
    __atomic_store_n(&bemod_image_loaded, 1, __ATOMIC_RELEASE);
#if defined(__APPLE__)
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] native image constructor executed");
#else
    (void)fprintf(stderr, "[BeMod] native image constructor executed\n");
#endif
}

int32_t BeModBootstrapLinkAnchor(void) {
    return __atomic_load_n(&bemod_image_loaded, __ATOMIC_ACQUIRE);
}
