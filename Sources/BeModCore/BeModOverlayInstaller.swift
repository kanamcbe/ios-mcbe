#if canImport(UIKit)
import UIKit
import ObjectiveC

/// Explicit attachment point for a host integration that has already obtained
/// the correct Minecraft-owned UIView on the main thread.
///
/// Installation is idempotent per host view: repeated calls return the same
/// overlay instead of stacking duplicate controls. This does not discover
/// Minecraft's private controller or install hooks.
@MainActor
public enum BeModOverlayInstaller {
    private static var overlayAssociationKey: UInt8 = 0

    @discardableResult
    public static func install(
        in hostView: UIView,
        scale: BeModMenuScale? = nil,
        settingsStore: BeModSettingsStore = BeModSettingsStore()
    ) -> BeModOverlayView {
        if let existing = objc_getAssociatedObject(
            hostView,
            &overlayAssociationKey
        ) as? BeModOverlayView {
            existing.installedHostView = hostView
            if existing.superview !== hostView {
                existing.removeFromSuperview()
                existing.frame = hostView.bounds
                existing.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                hostView.addSubview(existing)
            } else {
                existing.frame = hostView.bounds
            }
            hostView.bringSubviewToFront(existing)
            return existing
        }

        let overlay = BeModOverlayView(scale: scale, settingsStore: settingsStore)
        overlay.frame = hostView.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        hostView.addSubview(overlay)
        overlay.installedHostView = hostView
        hostView.bringSubviewToFront(overlay)
        objc_setAssociatedObject(
            hostView,
            &overlayAssociationKey,
            overlay,
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
        return overlay
    }

    public static func uninstall(_ overlay: BeModOverlayView) {
        if let hostView = overlay.installedHostView ?? overlay.superview,
           let associated = objc_getAssociatedObject(
               hostView,
               &overlayAssociationKey
           ) as? BeModOverlayView,
           associated === overlay {
            objc_setAssociatedObject(
                hostView,
                &overlayAssociationKey,
                nil,
                .OBJC_ASSOCIATION_RETAIN_NONATOMIC
            )
        }
        overlay.installedHostView = nil
        overlay.removeFromSuperview()
    }
}
#endif
