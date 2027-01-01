import Foundation
import CoreGraphics

/// Insets supplied by the Minecraft UI adapter in its current view coordinates.
public struct BeModOverlayInsets: Equatable, Sendable {
    public var top: Double
    public var right: Double
    public var bottom: Double
    public var left: Double

    public init(top: Double = 0, right: Double = 0, bottom: Double = 0, left: Double = 0) {
        self.top = top
        self.right = right
        self.bottom = bottom
        self.left = left
    }

}

/// Geometry for the floating overlay. Coordinates are in points, not pixels.
/// All visible controls are clamped to the safe viewport, including compact
/// landscape and unusually small host views.
public struct BeModOverlayLayout: Sendable {
    private static func contains(_ rect: CGRect, _ point: CGPoint) -> Bool {
        point.x >= rect.minX && point.x <= rect.maxX &&
        point.y >= rect.minY && point.y <= rect.maxY
    }

    public let modsFrame: CGRect?
    public let settingsFrame: CGRect?
    public let toggleFrame: CGRect

    public init(
        viewport: CGSize,
        safeInsets: BeModOverlayInsets = .init(),
        scale: BeModMenuScale = .medium,
        isExpanded: Bool
    ) {
        let width = max(0, viewport.width)
        let height = max(0, viewport.height)

        let safeLeft = min(max(0, CGFloat(safeInsets.left)), width)
        let safeRight = max(safeLeft, width - max(0, CGFloat(safeInsets.right)))
        let safeTop = min(max(0, CGFloat(safeInsets.top)), height)
        let safeBottom = max(safeTop, height - max(0, CGFloat(safeInsets.bottom)))
        let availableWidth = max(0, safeRight - safeLeft)
        let availableHeight = max(0, safeBottom - safeTop)

        let preferredDiameter: CGFloat
        switch scale {
        case .small: preferredDiameter = 44
        case .medium: preferredDiameter = 48
        case .large: preferredDiameter = 56
        }

        let margin = min(12, min(availableWidth / 10, availableHeight / 10))
        let spacing = min(8, availableWidth / 20)
        let diameter: CGFloat

        if isExpanded {
            // Two top-row shortcuts and the bottom toggle must all fit without
            // overlapping, even when the host view is short or narrow.
            let horizontalLimit = max(0, (availableWidth - (2 * margin) - spacing) / 2)
            let verticalLimit = max(0, (availableHeight - (2 * margin) - spacing) / 2)
            diameter = min(preferredDiameter, min(horizontalLimit, verticalLimit))
        } else {
            diameter = min(
                preferredDiameter,
                max(0, availableWidth - (2 * margin)),
                max(0, availableHeight - (2 * margin))
            )
        }

        let toggleX = safeRight - margin - diameter
        let toggleY = safeBottom - margin - diameter
        toggleFrame = CGRect(x: toggleX, y: toggleY, width: diameter, height: diameter)

        if isExpanded {
            let settingsX = safeRight - margin - diameter
            let modsX = settingsX - spacing - diameter
            let shortcutsY = safeTop + margin
            settingsFrame = CGRect(x: settingsX, y: shortcutsY, width: diameter, height: diameter)
            modsFrame = CGRect(x: modsX, y: shortcutsY, width: diameter, height: diameter)
        } else {
            modsFrame = nil
            settingsFrame = nil
        }
    }

    /// Returns a BeMod action only when the point hits one of its visible controls.
    /// A nil result means the adapter should leave the touch with Minecraft.
    public func hitTest(_ point: CGPoint) -> BeModOverlayAction? {
        if Self.contains(toggleFrame, point) { return .toggleOverlay }
        if let settingsFrame, Self.contains(settingsFrame, point) { return .settings }
        if let modsFrame, Self.contains(modsFrame, point) { return .mods }
        return nil
    }
}
