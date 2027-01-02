#if canImport(UIKit)
import UIKit

/// Explicit attachment point for a host integration that has already obtained
/// the correct Minecraft-owned UIView on the main thread.
///
/// This does not discover Minecraft's private controller or install hooks.
@MainActor
public enum BeModOverlayInstaller {
    @discardableResult
    public static func install(
        in hostView: UIView,
        scale: BeModMenuScale? = nil,
        settingsStore: BeModSettingsStore = BeModSettingsStore()
    ) -> BeModOverlayView {
        let overlay = BeModOverlayView(scale: scale, settingsStore: settingsStore)
        overlay.frame = hostView.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        hostView.addSubview(overlay)
        hostView.bringSubviewToFront(overlay)
        return overlay
    }

    public static func uninstall(_ overlay: BeModOverlayView) {
        overlay.removeFromSuperview()
    }
}
#endif
