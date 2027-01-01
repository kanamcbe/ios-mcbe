import Foundation

/// Describes a MOD package. This metadata model does not execute its payload.
public struct ModManifest: Codable, Equatable, Sendable {
    public static let supportedFormatVersion = 1

    public let formatVersion: Int
    public let identifier: String
    public let name: String
    public let version: String
    public let apiVersion: String
    public let kind: ModKind
    public let entrypoint: String?

    public init(
        formatVersion: Int = Self.supportedFormatVersion,
        identifier: String,
        name: String,
        version: String,
        apiVersion: String,
        kind: ModKind,
        entrypoint: String? = nil
    ) {
        self.formatVersion = formatVersion
        self.identifier = identifier
        self.name = name
        self.version = version
        self.apiVersion = apiVersion
        self.kind = kind
        self.entrypoint = entrypoint
    }

    private enum CodingKeys: String, CodingKey {
        case formatVersion, identifier, name, version, apiVersion, kind, entrypoint
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try container.decodeIfPresent(Int.self, forKey: .formatVersion)
            ?? Self.supportedFormatVersion
        identifier = try container.decode(String.self, forKey: .identifier)
        name = try container.decode(String.self, forKey: .name)
        version = try container.decode(String.self, forKey: .version)
        apiVersion = try container.decode(String.self, forKey: .apiVersion)
        kind = try container.decode(ModKind.self, forKey: .kind)
        entrypoint = try container.decodeIfPresent(String.self, forKey: .entrypoint)
    }

    /// Decodes JSON and rejects manifests that fail the package safety checks.
    public static func decodeValidated(from data: Data) throws -> Self {
        let manifest = try JSONDecoder().decode(Self.self, from: data)
        let errors = manifest.validationErrors()
        guard errors.isEmpty else {
            throw ManifestDecodingError.validationFailed(errors)
        }
        return manifest
    }

    public func validationErrors() -> [ManifestValidationError] {
        var errors: [ManifestValidationError] = []

        if formatVersion != Self.supportedFormatVersion {
            errors.append(.unsupportedFormatVersion(formatVersion))
        }
        if !Self.isValidIdentifier(identifier) {
            errors.append(.invalidIdentifier)
        }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append(.emptyName)
        }
        if !Self.isNonEmptyVersion(version) {
            errors.append(.invalidVersion)
        }
        if !Self.isNonEmptyVersion(apiVersion) {
            errors.append(.invalidAPIVersion)
        }
        if let entrypoint, !Self.isSafeRelativePath(entrypoint) {
            errors.append(.unsafeEntrypoint)
        }

        return errors
    }

    public var isValid: Bool {
        validationErrors().isEmpty
    }

    private static func isValidIdentifier(_ value: String) -> Bool {
        value.range(
            of: "^[a-z0-9]+([.-][a-z0-9]+)*$",
            options: .regularExpression
        ) != nil
    }

    private static func isNonEmptyVersion(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isSafeRelativePath(_ value: String) -> Bool {
        guard !value.isEmpty, !value.hasPrefix("/") else { return false }
        let components = value.split(separator: "/", omittingEmptySubsequences: false)
        return !components.contains { $0 == "." || $0 == ".." || $0.isEmpty }
    }
}

/// Payload categories are declarations only. Runtime support is tracked separately.
public enum ModKind: String, Codable, CaseIterable, Sendable {
    case bedrockAddon
    case resourcePack
    case behaviorPack
    case dataPack
    case wasm
    case nativeIOS
    case javaBridge
}

public enum ManifestValidationError: Error, Equatable, Sendable {
    case unsupportedFormatVersion(Int)
    case invalidIdentifier
    case emptyName
    case invalidVersion
    case invalidAPIVersion
    case unsafeEntrypoint
}

public enum ManifestDecodingError: Error, Equatable, Sendable {
    case validationFailed([ManifestValidationError])
}
