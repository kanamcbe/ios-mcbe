import Foundation

/// Navigation destinations for the in-game BeMod menu.
public enum BeModMenuPage: String, CaseIterable, Equatable, Sendable {
    case home
    case mods
    case settings
}

/// Stable identifiers for the two primary home-screen buttons.
public enum BeModMenuButton: String, CaseIterable, Equatable, Sendable {
    case mods
    case settings

    public var title: String {
        switch self {
        case .mods: return "Mods"
        case .settings: return "Settings"
        }
    }

    public var destination: BeModMenuPage {
        switch self {
        case .mods: return .mods
        case .settings: return .settings
        }
    }
}

/// Small platform-independent navigation model.
/// A Minecraft UI adapter will render these buttons and forward taps here.
public struct BeModMenuModel: Equatable, Sendable {
    public private(set) var page: BeModMenuPage = .home

    public init() {}

    public static let homeButtons: [BeModMenuButton] = [
        .mods,
        .settings
    ]

    public mutating func activate(_ button: BeModMenuButton) {
        page = button.destination
    }

    public mutating func goHome() {
        page = .home
    }
}
