#ifndef BEMOD_HOST_BRIDGE_TEST_SUPPORT_H
#define BEMOD_HOST_BRIDGE_TEST_SUPPORT_H

#include "BeModHostBridge.h"

#ifdef __cplusplus
extern "C" {
#endif

const BeModHostBridgeV1 *BeModTestMockHostBridgeV1(void);
const BeModHostBridgeV1 *BeModTestMalformedHostBridgeV1(void);

#ifdef __cplusplus
}
#endif

#endif
