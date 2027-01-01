import Foundation

/// Minimal process-local bootstrap state.
///
/// This deliberately does not access Minecraft internals. It is the first
/// native loading proof component and must be called explicitly by a host.
private enum BeModBootstrapState {
    static let lock = NSLock()
    static var initialized = false
}

/// C-callable entry point for a controlled host or a verified integration shim.
///
/// Returns 1 when initialized (including repeated calls), and 0 only if the
/// implementation is changed to report an initialization failure.
@_cdecl("BeModInitialize")
public func BeModInitialize() -> Int32 {
    BeModBootstrapState.lock.lock()
    defer { BeModBootstrapState.lock.unlock() }

    guard !BeModBootstrapState.initialized else {
        return 1
    }

    NSLog("[BeMod] Initialized — bootstrap only; no Minecraft API connected")
    BeModBootstrapState.initialized = true
    return 1
}

/// C-callable status query. Returns 1 after initialization, otherwise 0.
@_cdecl("BeModGetStatus")
public func BeModGetStatus() -> Int32 {
    BeModBootstrapState.lock.lock()
    defer { BeModBootstrapState.lock.unlock() }
    return BeModBootstrapState.initialized ? 1 : 0
}
