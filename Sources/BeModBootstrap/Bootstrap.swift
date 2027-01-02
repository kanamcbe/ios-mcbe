import Foundation
import BeModBootstrapEntry

/// Minimal process-local bootstrap state.
///
/// The C entry target owns the image-load constructor. This Swift API is a
/// later explicit initialization/status surface; it does not access Minecraft
/// internals. A separate, version-pinned UIKit layout hook is installed by the C entry.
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


#if canImport(UIKit)
import UIKit
import BeModCore

/// Explicit UIKit attachment API for a host integration that has already
/// obtained Minecraft's live UIView on the main thread.
/// The lifecycle hook supplies the controller-owned host view automatically.
@MainActor
public enum BeModHostIntegration {
    @discardableResult
    public static func installOverlay(
        in minecraftHostView: UIView,
        scale: BeModMenuScale? = nil,
        settingsStore: BeModSettingsStore = BeModSettingsStore()
    ) -> BeModOverlayView {
        BeModOverlayInstaller.install(
            in: minecraftHostView,
            scale: scale,
            settingsStore: settingsStore
        )
    }

    public static func uninstallOverlay(_ overlay: BeModOverlayView) {
        BeModOverlayInstaller.uninstall(overlay)
    }
}

/// C-callable bridge used by the version-pinned UIKit lifecycle hook.
/// Minecraft's viewDidLayoutSubviews callback is expected on the main thread;
/// fail closed rather than touching UIKit from an unexpected thread.
@_cdecl("BeModAttachOverlayToView")
public func BeModAttachOverlayToView(_ hostView: UnsafeMutableRawPointer?) {
    guard let hostView, Thread.isMainThread else {
        NSLog("[BeMod] UIKit attachment skipped: missing view or non-main thread")
        return
    }
    let view = Unmanaged<UIView>.fromOpaque(hostView).takeUnretainedValue()
    MainActor.assumeIsolated {
        _ = BeModHostIntegration.installOverlay(in: view)
    }
}
#endif
