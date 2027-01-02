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
static const BeModHostBridgeV1 * volatile bemod_host_bridge = 0;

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

static volatile int32_t bemod_minecraft_entry_called = 0;

/* First in-process proof seam. Deliberately advertises no game capabilities. */
void BeModMinecraftEntryV1(void) {
    if (__atomic_exchange_n(&bemod_minecraft_entry_called, 1, __ATOMIC_ACQ_REL)) {
        return;
    }
    if (!BeModBootstrapInitialize()) {
#if defined(__APPLE__)
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] Minecraft entry reached but bootstrap init failed");
#endif
        return;
    }
#if defined(__APPLE__)
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] MINECRAFT_ENTRY_V1 build=1.26.71");
#endif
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

BeModBridgeResult BeModRegisterHostBridgeV1(const BeModHostBridgeV1 *bridge) {
    BeModHostInfoV1 host_info;
    BeModBridgeResult result = BeModHostBridgeQueryHostInfoV1(bridge, &host_info);
    if (result != BEMOD_BRIDGE_OK) {
        return result;
    }

    const BeModHostBridgeV1 *expected = 0;
    if (__atomic_compare_exchange_n(
            &bemod_host_bridge, &expected, bridge, 0,
            __ATOMIC_RELEASE, __ATOMIC_ACQUIRE)) {
        return BEMOD_BRIDGE_OK;
    }

    return expected == bridge ? BEMOD_BRIDGE_OK : BEMOD_BRIDGE_NOT_READY;
}

BeModBridgeResult BeModCopyHostInfoV1(BeModHostInfoV1 *out_info) {
    if (out_info == 0) {
        return BEMOD_BRIDGE_INVALID_ARGUMENT;
    }

    const BeModHostBridgeV1 *bridge =
        __atomic_load_n(&bemod_host_bridge, __ATOMIC_ACQUIRE);
    if (bridge == 0) {
        *out_info = (BeModHostInfoV1){0};
        return BEMOD_BRIDGE_NOT_READY;
    }

    return BeModHostBridgeQueryHostInfoV1(bridge, out_info);
}

BeModBridgeResult BeModCopyGameSnapshotV1(BeModGameSnapshotV1 *out_snapshot) {
    if (out_snapshot == 0) {
        return BEMOD_BRIDGE_INVALID_ARGUMENT;
    }
    *out_snapshot = (BeModGameSnapshotV1){0};

    const BeModHostBridgeV1 *bridge =
        __atomic_load_n(&bemod_host_bridge, __ATOMIC_ACQUIRE);
    if (bridge == 0) {
        return BEMOD_BRIDGE_NOT_READY;
    }

    BeModHostInfoV1 host_info;
    BeModBridgeResult result = BeModHostBridgeQueryHostInfoV1(bridge, &host_info);
    if (result != BEMOD_BRIDGE_OK) {
        return result;
    }
    if ((host_info.capabilities & BEMOD_CAP_GAME_SNAPSHOT) == 0 ||
        bridge->get_game_snapshot == 0) {
        return BEMOD_BRIDGE_NOT_SUPPORTED;
    }

    out_snapshot->struct_size = (uint32_t)sizeof(BeModGameSnapshotV1);
    result = bridge->get_game_snapshot(bridge->host_context, out_snapshot);
    if (result != BEMOD_BRIDGE_OK) {
        *out_snapshot = (BeModGameSnapshotV1){0};
        return result;
    }

    if (out_snapshot->struct_size < (uint32_t)sizeof(BeModGameSnapshotV1) ||
        out_snapshot->phase > BEMOD_GAME_PHASE_IN_WORLD) {
        *out_snapshot = (BeModGameSnapshotV1){0};
        return BEMOD_BRIDGE_INVALID_ARGUMENT;
    }

    return BEMOD_BRIDGE_OK;
}
