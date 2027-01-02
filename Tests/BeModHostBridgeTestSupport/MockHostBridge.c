#include "BeModHostBridgeTestSupport.h"
#include <string.h>

static BeModBridgeResult mock_get_host_info(
    void *context, BeModHostInfoV1 *out_info
) {
    (void)context;
    if (out_info == 0) return BEMOD_BRIDGE_INVALID_ARGUMENT;
    memset(out_info, 0, sizeof(*out_info));
    out_info->struct_size = (uint32_t)sizeof(*out_info);
    out_info->abi_major = BEMOD_HOST_BRIDGE_ABI_MAJOR;
    out_info->abi_minor = BEMOD_HOST_BRIDGE_ABI_MINOR;
    out_info->platform = 1u;
    out_info->architecture = 1u;
    out_info->capabilities = BEMOD_CAP_DIAGNOSTICS | BEMOD_CAP_GAME_SNAPSHOT;
    memcpy(out_info->game_build, "mock-bedrock-1.0", sizeof("mock-bedrock-1.0"));
    return BEMOD_BRIDGE_OK;
}

static BeModBridgeResult mock_get_snapshot(
    void *context, BeModGameSnapshotV1 *out_snapshot
) {
    (void)context;
    if (out_snapshot == 0) return BEMOD_BRIDGE_INVALID_ARGUMENT;
    out_snapshot->struct_size = (uint32_t)sizeof(*out_snapshot);
    out_snapshot->phase = BEMOD_GAME_PHASE_IN_WORLD;
    out_snapshot->monotonic_time_ns = UINT64_C(123456789);
    return BEMOD_BRIDGE_OK;
}

static BeModBridgeResult mock_write_diagnostic(
    void *context, uint32_t level, const char *message
) {
    (void)context; (void)level;
    return message != 0 ? BEMOD_BRIDGE_OK : BEMOD_BRIDGE_INVALID_ARGUMENT;
}

static const BeModHostBridgeV1 mock_bridge = {
    .struct_size = (uint32_t)sizeof(BeModHostBridgeV1),
    .abi_major = BEMOD_HOST_BRIDGE_ABI_MAJOR,
    .abi_minor = BEMOD_HOST_BRIDGE_ABI_MINOR,
    .host_context = 0,
    .get_host_info = mock_get_host_info,
    .get_game_snapshot = mock_get_snapshot,
    .subscribe_lifecycle = 0,
    .unsubscribe_lifecycle = 0,
    .write_diagnostic = mock_write_diagnostic
};

static BeModBridgeResult malformed_get_host_info(
    void *context, BeModHostInfoV1 *out_info
) {
    (void)context;
    if (out_info == 0) return BEMOD_BRIDGE_INVALID_ARGUMENT;
    memset(out_info, 'X', sizeof(*out_info));
    out_info->struct_size = (uint32_t)sizeof(*out_info);
    out_info->abi_major = BEMOD_HOST_BRIDGE_ABI_MAJOR;
    out_info->abi_minor = BEMOD_HOST_BRIDGE_ABI_MINOR;
    out_info->capabilities = 0;
    return BEMOD_BRIDGE_OK;
}

static const BeModHostBridgeV1 malformed_bridge = {
    .struct_size = (uint32_t)sizeof(BeModHostBridgeV1),
    .abi_major = BEMOD_HOST_BRIDGE_ABI_MAJOR,
    .abi_minor = BEMOD_HOST_BRIDGE_ABI_MINOR,
    .host_context = 0,
    .get_host_info = malformed_get_host_info,
    .get_game_snapshot = 0,
    .subscribe_lifecycle = 0,
    .unsubscribe_lifecycle = 0,
    .write_diagnostic = mock_write_diagnostic
};

const BeModHostBridgeV1 *BeModTestMockHostBridgeV1(void) {
    return &mock_bridge;
}

const BeModHostBridgeV1 *BeModTestMalformedHostBridgeV1(void) {
    return &malformed_bridge;
}
