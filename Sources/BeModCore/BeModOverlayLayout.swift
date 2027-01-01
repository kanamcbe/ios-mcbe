import Foundation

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
public struct BeModOverlayLayout: Equatable, Sendable {
    public let modsFrame: CGRect?
    public let settingsFrame: CGRect?
    public let toggleFrame: CGRect

    public init(
        viewport: CGSize,
        safeInsets: BeModOverlayInsets = .init(),
        scale: BeModMenuScale = .medium,
        isExpanded: Bool
    ) {
        let diameter: CGFloat
        switch scale {
        case .small: diameter = 44
        case .medium: diameter = 48
        case .large: diameter = 56
        }

        let margin: CGFloat = 12
        let spacing: CGFloat = 8
        let rightEdge = max(0, viewport.width - CGFloat(safeInsets.right) - margin)
        let top = min(max(CGFloat(safeInsets.top) + margin, 0), max(0, viewport.height - diameter))
        let bottom = max(0, viewport.height - CGFloat(safeInsets.bottom) - margin - diameter)

        toggleFrame = CGRect(
            x: max(0, rightEdge - diameter),
            y: bottom,
            width: diameter,
            height: diameter
        )

        if isExpanded {
            let settingsX = max(0, rightEdge - diameter)
            let modsX = max(0, settingsX - diameter - spacing)
            settingsFrame = CGRect(x: settingsX, y: top, width: diameter, height: diameter)
            modsFrame = CGRect(x: modsX, y: top, width: diameter, height: diameter)
        } else {
            modsFrame = nil
            settingsFrame = nil
        }
    }

    /// Returns a BeMod action only when the point hits one of its visible controls.
    /// A nil result means the adapter should leave the touch with Minecraft.
    public func hitTest(_ point: CGPoint) -> BeModOverlayAction? {
        if toggleFrame.contains(point) { return .toggleOverlay }
        if let settingsFrame, settingsFrame.contains(point) { return .settings }
        if let modsFrame, modsFrame.contains(point) { return .mods }
        return nil
    }
}
