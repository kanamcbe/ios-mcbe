import Foundation

/// Persists BeMod preferences in the host app's UserDefaults domain.
/// The Minecraft integration must provide a storage domain it is authorized to use.
public struct BeModSettingsStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "bemod.settings.v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> BeModSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(BeModSettings.self, from: data) else {
            return .defaults
        }
        return settings
    }

    public func save(_ settings: BeModSettings) throws {
        let data = try JSONEncoder().encode(settings)
        defaults.set(data, forKey: key)
    }

    public func reset() {
        defaults.removeObject(forKey: key)
    }
}
