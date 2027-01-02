import Foundation

/// Stable identifier for a capability exposed by BeMod Core.
public struct BeModCapabilityID: RawRepresentable, Hashable, Codable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public var description: String { rawValue }

    public init?(rawValue: String) {
        let pattern = "^[a-z][a-z0-9]*(\\.[a-z][a-z0-9]*)*$"
        guard rawValue.range(of: pattern, options: .regularExpression) != nil else { return nil }
        self.rawValue = rawValue
    }

    public init(_ value: String) throws {
        guard let parsed = Self(rawValue: value) else { throw BeModCapabilityError.invalidIdentifier(value) }
        self = parsed
    }
}

/// Semantic version used by the public Universal API contract.
public struct BeModAPIVersion: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int = 0, patch: Int = 0) {
        self.major = max(0, major)
        self.minor = max(0, minor)
        self.patch = max(0, patch)
    }

    public init?(_ value: String) {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else { return nil }
        self.init(
            major: numbers[0],
            minor: numbers.count > 1 ? numbers[1] : 0,
            patch: numbers.count > 2 ? numbers[2] : 0
        )
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    /// Compatibility is intentionally conservative: same major, provider version >= requested.
    public func satisfies(_ required: Self) -> Bool {
        major == required.major && self >= required
    }
}

public struct BeModCapabilityDescriptor: Equatable, Sendable {
    public let id: BeModCapabilityID
    public let version: BeModAPIVersion
    public let summary: String
    public let requiredPermissions: Set<String>
    public let minimumHostBuild: String?

    public init(
        id: BeModCapabilityID,
        version: BeModAPIVersion,
        summary: String,
        requiredPermissions: Set<String> = [],
        minimumHostBuild: String? = nil
    ) {
        self.id = id
        self.version = version
        self.summary = summary
        self.requiredPermissions = requiredPermissions
        self.minimumHostBuild = minimumHostBuild
    }
}

public enum BeModCapabilityAvailability: Equatable, Sendable {
    case available
    case unavailable(reason: String)
}

/// Providers are registered by trusted host/runtime integration code, never by MOD manifests.
public protocol BeModCapabilityProvider: AnyObject {
    var descriptor: BeModCapabilityDescriptor { get }
    var availability: BeModCapabilityAvailability { get }
}

public enum BeModCapabilityError: Error, Equatable, Sendable {
    case invalidIdentifier(String)
    case duplicateProvider(BeModCapabilityID)
    case providerNotFound(BeModCapabilityID)
    case unsupportedCapability(BeModCapabilityID)
    case incompatibleVersion(required: BeModAPIVersion, provided: BeModAPIVersion)
}

/// Thread-safe, process-local source of truth for host capability providers.
public final class BeModCapabilityRegistry {
    private let lock = NSRecursiveLock()
    private var providers: [BeModCapabilityID: any BeModCapabilityProvider] = [:]

    public init() {}

    public func register(_ provider: any BeModCapabilityProvider) throws {
        lock.lock()
        defer { lock.unlock() }
        let id = provider.descriptor.id
        guard providers[id] == nil else { throw BeModCapabilityError.duplicateProvider(id) }
        providers[id] = provider
    }

    @discardableResult
    public func unregister(_ id: BeModCapabilityID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return providers.removeValue(forKey: id) != nil
    }

    public func provider(for id: BeModCapabilityID) -> (any BeModCapabilityProvider)? {
        lock.lock()
        defer { lock.unlock() }
        return providers[id]
    }

    public func descriptor(for id: BeModCapabilityID) -> BeModCapabilityDescriptor? {
        provider(for: id)?.descriptor
    }

    public func isAvailable(_ id: BeModCapabilityID) -> Bool {
        guard let provider = provider(for: id) else { return false }
        return provider.availability == .available
    }

    public func require(
        _ id: BeModCapabilityID,
        minimumVersion: BeModAPIVersion? = nil
    ) throws -> any BeModCapabilityProvider {
        guard let provider = provider(for: id) else {
            throw BeModCapabilityError.providerNotFound(id)
        }
        guard provider.availability == .available else {
            throw BeModCapabilityError.unsupportedCapability(id)
        }
        if let minimumVersion, !provider.descriptor.version.satisfies(minimumVersion) {
            throw BeModCapabilityError.incompatibleVersion(
                required: minimumVersion,
                provided: provider.descriptor.version
            )
        }
        return provider
    }

    public func descriptors() -> [BeModCapabilityDescriptor] {
        lock.lock()
        defer { lock.unlock() }
        return providers.values.map { $0.descriptor }.sorted { $0.id.rawValue < $1.id.rawValue }
    }
}
