import Foundation

/// Sections displayed by the BeMod Settings page.
public enum BeModSettingsSection: String, CaseIterable, Equatable, Sendable {
    case general
    case interface
    case diagnostics

    public var title: String {
        switch self {
        case .general: return "General"
        case .interface: return "Interface"
        case .diagnostics: return "Diagnostics"
        }
    }
}

/// User-selectable menu sizing. This is presentation preference, not a
/// Minecraft render-scale override.
public enum BeModMenuScale: String, Codable, CaseIterable, Equatable, Sendable {
    case small
    case medium
    case large
}

/// Controls the verbosity of BeMod's own diagnostic messages.
public enum BeModLogLevel: String, Codable, CaseIterable, Equatable, Sendable {
    case errors
    case info
    case debug
}

/// BeMod preferences. These values configure BeMod's own UI and diagnostics;
/// they do not change Minecraft graphics, gameplay, network, or permissions.
public struct BeModSettings: Codable, Equatable, Sendable {
    public var showMenuShortcut: Bool
    public var reopenLastPage: Bool
    public var menuScale: BeModMenuScale
    public var logLevel: BeModLogLevel
    public var saveDiagnosticLog: Bool

    public init(
        showMenuShortcut: Bool = true,
        reopenLastPage: Bool = false,
        menuScale: BeModMenuScale = .medium,
        logLevel: BeModLogLevel = .info,
        saveDiagnosticLog: Bool = true
    ) {
        self.showMenuShortcut = showMenuShortcut
        self.reopenLastPage = reopenLastPage
        self.menuScale = menuScale
        self.logLevel = logLevel
        self.saveDiagnosticLog = saveDiagnosticLog
    }

    public static let defaults = BeModSettings()
}
