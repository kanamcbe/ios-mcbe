import Foundation

public enum ModPackageLayoutError: Error, Equatable, Sendable {
    case missingRootManifest
    case manifestIsDirectory
    case missingEntrypoint(String)
    case entrypointIsDirectory(String)
}

/// Validates the required file layout after ZIP metadata has been inspected
/// and the manifest has been decoded and validated by the caller.
///
/// This deliberately does not extract files or execute payloads.
public enum ModPackageLayout {
    public static let manifestPath = "manifest.json"

    @discardableResult
    public static func validate(
        entries: [ModArchiveEntry],
        manifest: ModManifest
    ) throws -> [ModArchiveEntry] {
        guard let manifestEntry = entries.first(where: { $0.path == manifestPath }) else {
            throw ModPackageLayoutError.missingRootManifest
        }
        guard !manifestEntry.isDirectory else {
            throw ModPackageLayoutError.manifestIsDirectory
        }

        if let entrypoint = manifest.entrypoint {
            guard let entry = entries.first(where: { $0.path == entrypoint }) else {
                throw ModPackageLayoutError.missingEntrypoint(entrypoint)
            }
            guard !entry.isDirectory else {
                throw ModPackageLayoutError.entrypointIsDirectory(entrypoint)
            }
        }

        return entries
    }

    /// Runs ZIP metadata checks and then validates the package's root layout.
    /// The caller must separately decode manifest.json and pass its validated model.
    @discardableResult
    public static func inspect(
        archive: Data,
        manifest: ModManifest,
        limits: ModArchiveLimits = ModArchiveLimits()
    ) throws -> [ModArchiveEntry] {
        let entries = try ModArchiveInspector.inspect(archive, limits: limits)
        return try validate(entries: entries, manifest: manifest)
    }
}
