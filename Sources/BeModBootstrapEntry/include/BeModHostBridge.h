#ifndef BEMOD_HOST_BRIDGE_H
#define BEMOD_HOST_BRIDGE_H

/*
 * BeMod Host Bridge — provisional C ABI draft.
 *
 * This header defines the boundary between a Minecraft-specific integration
 * shim and the BeMod runtime. It is NOT evidence that any Minecraft callback
 * or game state is currently available. An adapter must return
 * BEMOD_BRIDGE_NOT_SUPPORTED for every operation it cannot prove and safely
 * implement on the exact game build.
 *
 * ABI status: draft 0.1.0. Do not ship third-party binary modules against this
 * draft until the ABI is frozen and the HB0-HB4 verification gates pass.
 */

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define BEMOD_HOST_BRIDGE_ABI_MAJOR 0u
#define BEMOD_HOST_BRIDGE_ABI_MINOR 1u
#define BEMOD_HOST_BRIDGE_GAME_BUILD_CAPACITY 64u

typedef int32_t BeModBridgeResult;
enum {
    BEMOD_BRIDGE_OK = 0,
    BEMOD_BRIDGE_NOT_READY = 1,
    BEMOD_BRIDGE_NOT_SUPPORTED = 2,
    BEMOD_BRIDGE_ABI_MISMATCH = 3,
    BEMOD_BRIDGE_INVALID_ARGUMENT = 4,
    BEMOD_BRIDGE_WRONG_THREAD = 5,
    BEMOD_BRIDGE_INTERNAL_ERROR = 6
};

typedef uint64_t BeModBridgeCapabilities;
enum {
    BEMOD_CAP_DIAGNOSTICS       = UINT64_C(1) << 0,
    BEMOD_CAP_GAME_SNAPSHOT     = UINT64_C(1) << 1,
    BEMOD_CAP_LIFECYCLE_EVENTS  = UINT64_C(1) << 2
};

typedef uint32_t BeModGamePhase;
enum {
    BEMOD_GAME_PHASE_UNKNOWN = 0,
    BEMOD_GAME_PHASE_MENU = 1,
    BEMOD_GAME_PHASE_LOADING = 2,
    BEMOD_GAME_PHASE_IN_WORLD = 3
};

/* All strings are fixed-size UTF-8 copies, NUL-terminated by the provider. */
typedef struct BeModHostInfoV1 {
    uint32_t struct_size;
    uint16_t abi_major;
    uint16_t abi_minor;
    uint32_t platform;       /* 1 = iOS */
    uint32_t architecture;   /* 1 = arm64 */
    BeModBridgeCapabilities capabilities;
    char game_build[BEMOD_HOST_BRIDGE_GAME_BUILD_CAPACITY];
} BeModHostInfoV1;

/* Snapshot contains copied values only; it never exposes Minecraft pointers. */
typedef struct BeModGameSnapshotV1 {
    uint32_t struct_size;
    BeModGamePhase phase;
    uint64_t monotonic_time_ns;
} BeModGameSnapshotV1;

typedef void (*BeModLifecycleCallbackV1)(
    void *user_context,
    const BeModGameSnapshotV1 *snapshot
);

typedef struct BeModHostBridgeV1 {
    uint32_t struct_size;
    uint16_t abi_major;
    uint16_t abi_minor;
    void *host_context;

    BeModBridgeResult (*get_host_info)(
        void *host_context,
        BeModHostInfoV1 *out_info
    );
    BeModBridgeResult (*get_game_snapshot)(
        void *host_context,
        BeModGameSnapshotV1 *out_snapshot
    );
    BeModBridgeResult (*subscribe_lifecycle)(
        void *host_context,
        BeModLifecycleCallbackV1 callback,
        void *user_context,
        uint64_t *out_subscription
    );
    BeModBridgeResult (*unsubscribe_lifecycle)(
        void *host_context,
        uint64_t subscription
    );
    BeModBridgeResult (*write_diagnostic)(
        void *host_context,
        uint32_t level,
        const char *utf8_message
    );
} BeModHostBridgeV1;

/*
 * Validate the table before use. This checks only ABI shape and required
 * function pointers; it does not prove the host implementation is trustworthy.
 */
static inline BeModBridgeResult
BeModHostBridgeValidateV1(const BeModHostBridgeV1 *bridge) {
    if (bridge == 0 || bridge->struct_size < (uint32_t)sizeof(BeModHostBridgeV1)) {
        return BEMOD_BRIDGE_INVALID_ARGUMENT;
    }
    if (bridge->abi_major != BEMOD_HOST_BRIDGE_ABI_MAJOR) {
        return BEMOD_BRIDGE_ABI_MISMATCH;
    }
    if (bridge->get_host_info == 0 || bridge->write_diagnostic == 0) {
        return BEMOD_BRIDGE_INVALID_ARGUMENT;
    }
    return BEMOD_BRIDGE_OK;
}

#ifdef __cplusplus
}
#endif

#endif /* BEMOD_HOST_BRIDGE_H */
