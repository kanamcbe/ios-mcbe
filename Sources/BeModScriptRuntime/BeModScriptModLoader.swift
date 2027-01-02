import Foundation

public struct BeModScriptLoadFailure: Equatable {
    public let folder: String
    public let reason: String
}

public struct BeModScriptLoadReport {
    public let loadedIdentifiers: [String]
    public let failures: [BeModScriptLoadFailure]
}

/// Discovers directory-based script MODs and routes host events to enabled modules.
/// The host must call this loader and dispatch events from the runtime's serialized thread.
public final class BeModScriptModLoader {
    public private(set) var modules: [String: BeModScriptModule] = [:]

    public init() {}

    @discardableResult
    public func loadAll(from modsDirectory: URL) -> BeModScriptLoadReport {
        var loaded: [String] = []
        var failures: [BeModScriptLoadFailure] = []
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(
                at: modsDirectory,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ).sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            return BeModScriptLoadReport(
                loadedIdentifiers: [],
                failures: [BeModScriptLoadFailure(folder: modsDirectory.lastPathComponent,
                                                  reason: error.localizedDescription)]
            )
        }

        for url in urls {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
            guard values?.isDirectory == true else { continue }
            do {
                let module = try BeModScriptModule(directoryURL: url)
                guard modules[module.manifest.identifier] == nil else {
                    failures.append(BeModScriptLoadFailure(
                        folder: url.lastPathComponent,
                        reason: "Duplicate MOD identifier: \(module.manifest.identifier)"
                    ))
                    continue
                }
                modules[module.manifest.identifier] = module
                loaded.append(module.manifest.identifier)
            } catch {
                failures.append(BeModScriptLoadFailure(
                    folder: url.lastPathComponent,
                    reason: error.localizedDescription
                ))
            }
        }
        return BeModScriptLoadReport(loadedIdentifiers: loaded, failures: failures)
    }

    @discardableResult
    public func enable(_ identifier: String) -> Bool {
        guard let module = modules[identifier] else { return false }
        module.enable()
        return true
    }

    @discardableResult
    public func disable(_ identifier: String) -> Bool {
        guard let module = modules[identifier] else { return false }
        module.disable()
        return true
    }

    public func dispatch(hook: String, payload: [String: Any]) -> [Any] {
        modules.values
            .sorted { $0.manifest.identifier < $1.manifest.identifier }
            .flatMap { $0.dispatch(hook: hook, payload: payload) }
    }
}
