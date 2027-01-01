import Foundation
import BeModBootstrapEntry

/// Minimal process-local bootstrap state.
///
/// The C entry target owns the image-load constructor. This Swift API is a
/// later explicit initialization/status surface; it does not access Minecraft
/// internals or claim that a game callback has been connected.
private enum BeModBootstrapState {
    static let lock = NSLock()
    static var initialized = false
}

/// C-callable entry point for the verified in-process host.
///
/// Returns 1 when initialized, and 0 if the native image constructor has not
/// executed. The constructor marker itself is emitted when the image is loaded.
@_cdecl("BeModInitialize")
public func BeModInitialize() -> Int32 {
    BeModBootstrapState.lock.lock()
    defer { BeModBootstrapState.lock.unlock() }

    guard BeModBootstrapLinkAnchor() == 1 else {
        return 0
    }

    guard !BeModBootstrapState.initialized else {
        return 1
    }

    NSLog("[BeMod] Bootstrap initialized — no Minecraft API connected")
    BeModBootstrapState.initialized = true
    return 1
}

/// C-callable status query. Returns 1 after explicit initialization, otherwise 0.
@_cdecl("BeModGetStatus")
public func BeModGetStatus() -> Int32 {
    BeModBootstrapState.lock.lock()
    defer { BeModBootstrapState.lock.unlock() }
    return BeModBootstrapState.initialized ? 1 : 0
}
