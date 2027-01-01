#ifndef BEMOD_BOOTSTRAP_ENTRY_H
#define BEMOD_BOOTSTRAP_ENTRY_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Returns 1 after the native image constructor has executed, otherwise 0.
int32_t BeModBootstrapLinkAnchor(void);

#ifdef __cplusplus
}
#endif

#endif
