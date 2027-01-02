#ifndef BEMOD_BOOTSTRAP_ENTRY_H
#define BEMOD_BOOTSTRAP_ENTRY_H

#include <stdint.h>
#include "BeModHostBridge.h"

#ifdef __cplusplus
extern "C" {
#endif

/// Bootstrap lifecycle states. A loaded image is not necessarily initialized.
typedef enum BeModBootstrapStatus {
    BeModBootstrapStatusNotLoaded = 0,
    BeModBootstrapStatusLoaded = 1,
    BeModBootstrapStatusInitialized = 2
} BeModBootstrapStatus;

/// Returns 1 after the native image constructor has executed, otherwise 0.
int32_t BeModBootstrapLinkAnchor(void);

/// Performs BeMod's currently safe, standalone bootstrap initialization.
/// This does not inspect or modify Minecraft internals and is idempotent.
int32_t BeModBootstrapInitialize(void);

/// Returns one of BeModBootstrapStatus values above.
int32_t BeModBootstrapGetStatus(void);

/// Returns the semantic version of this bootstrap build.
const char *BeModBootstrapGetVersion(void);

/// Schedules version-pinned Minecraft UIKit host-view discovery on the main queue.
void BeModInstallMinecraftUIKitHook(void);

#ifdef __cplusplus
}
#endif

#endif
