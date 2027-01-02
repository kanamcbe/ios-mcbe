#ifndef BEMOD_BOOTSTRAP_ENTRY_H
#define BEMOD_BOOTSTRAP_ENTRY_H

#include <stdint.h>
#include "BeModHostBridge.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum BeModBootstrapStatus {
    BeModBootstrapStatusNotLoaded = 0,
    BeModBootstrapStatusLoaded = 1,
    BeModBootstrapStatusInitialized = 2
} BeModBootstrapStatus;

int32_t BeModBootstrapLinkAnchor(void);
int32_t BeModBootstrapInitialize(void);
int32_t BeModBootstrapGetStatus(void);
const char *BeModBootstrapGetVersion(void);

/// Called from the version-pinned Minecraft viewDidLoad seam inside the game process.
/// This is an entry-marker/bootstrap proof only; it does not yet expose game APIs.
void BeModMinecraftEntryV1(void);

BeModBridgeResult BeModRegisterHostBridgeV1(const BeModHostBridgeV1 *bridge);
BeModBridgeResult BeModCopyHostInfoV1(BeModHostInfoV1 *out_info);
BeModBridgeResult BeModCopyGameSnapshotV1(BeModGameSnapshotV1 *out_snapshot);

void BeModInstallMinecraftUIKitHook(void);

#ifdef __cplusplus
}
#endif

#endif
