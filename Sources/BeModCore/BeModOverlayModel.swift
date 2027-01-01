import Foundation

/// Pages that can be opened from the floating BeMod overlay.
public enum BeModMenuPage: String, CaseIterable, Equatable, Sendable {
    case mods
    case settings
}

/// Actions exposed by the in-game floating BeMod overlay.
public enum BeModOverlayAction: String, CaseIterable, Equatable, Sendable {
    case mods
    case settings
    case toggleOverlay
}

/// The overlay starts collapsed so it does not cover gameplay on launch.
public struct BeModOverlayModel: Equatable, Sendable {
    public private(set) var isExpanded: Bool

    public init(isExpanded: Bool = false) {
        self.isExpanded = isExpanded
    }

    /// The two page shortcuts are visible only while the overlay is expanded.
    public var visibleActions: [BeModOverlayAction] {
        guard isExpanded else { return [] }
        return [.mods, .settings]
    }

    /// The floating toggle remains available in either state.
    public var toggleIsVisible: Bool { true }

    public mutating func activate(_ action: BeModOverlayAction) -> BeModMenuPage? {
        switch action {
        case .mods:
            return isExpanded ? .mods : nil
        case .settings:
            return isExpanded ? .settings : nil
        case .toggleOverlay:
            isExpanded.toggle()
            return nil
        }
    }

    /// A touch outside an actual BeMod control must be passed to Minecraft.
    /// The UI adapter supplies the hit-test result; this model never consumes
    /// arbitrary gameplay touches.
    public func routesTouch(to action: BeModOverlayAction?) -> Bool {
        guard let action else { return false }
        switch action {
        case .toggleOverlay:
            return true
        case .mods, .settings:
            return isExpanded
        }
    }
}
