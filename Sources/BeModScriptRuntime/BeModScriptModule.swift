import Foundation
import JavaScriptCore

public struct BeModScriptManifest: Decodable, Equatable, Sendable {
    public let formatVersion: Int
    public let identifier: String
    public let name: String
    public let version: String
    public let apiVersion: String
    public let runtime: String
    public let entrypoint: String
    public let hooks: [String]

    public init(
        formatVersion: Int = 1,
        identifier: String,
        name: String,
        version: String,
        apiVersion: String = "1",
        runtime: String = "javascriptcore",
        entrypoint: String = "main.js",
        hooks: [String]
    ) {
        self.formatVersion = formatVersion
        self.identifier = identifier
        self.name = name
        self.version = version
        self.apiVersion = apiVersion
        self.runtime = runtime
        self.entrypoint = entrypoint
        self.hooks = hooks
    }

    public func validate() throws {
        guard formatVersion == 1 else { throw BeModScriptRuntimeError.unsupportedManifestVersion }
        guard identifier.range(of: "^[a-z0-9]+([.-][a-z0-9]+)*$", options: .regularExpression) != nil else {
            throw BeModScriptRuntimeError.invalidIdentifier
        }
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !version.isEmpty, !apiVersion.isEmpty else {
            throw BeModScriptRuntimeError.invalidManifest
        }
        guard runtime == "javascriptcore" else {
            throw BeModScriptRuntimeError.unsupportedRuntime(runtime)
        }
        guard Self.isSafeRelativePath(entrypoint) else {
            throw BeModScriptRuntimeError.unsafeEntrypoint
        }
        guard Set(hooks).count == hooks.count,
              hooks.allSatisfy({ $0.hasPrefix("minecraft.") && $0.count <= 128 }) else {
            throw BeModScriptRuntimeError.invalidHookDeclaration
        }
    }

    private static func isSafeRelativePath(_ value: String) -> Bool {
        guard !value.isEmpty, !value.hasPrefix("/"), !value.contains("\\") else { return false }
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        return !parts.contains { $0.isEmpty || $0 == "." || $0 == ".." }
    }
}

public enum BeModScriptRuntimeError: Error, Equatable {
    case unsupportedManifestVersion
    case invalidIdentifier
    case invalidManifest
    case unsupportedRuntime(String)
    case unsafeEntrypoint
    case invalidHookDeclaration
    case undeclaredHook(String)
    case missingFile(String)
    case javascriptException(String)
    case runtimeUnavailable
}

public enum BeModScriptModuleState: Equatable {
    case discovered
    case loaded
    case failed(String)
}

/// Executes file-based JavaScript MODs in JavaScriptCore. Game hooks are supplied
/// by the in-process Minecraft adapter; a module cannot create game access itself.
public final class BeModScriptModule {
    public let manifest: BeModScriptManifest
    public private(set) var state: BeModScriptModuleState = .discovered
    public private(set) var isEnabled = false

    private let context: JSContext
    private var handlers: [String: [JSValue]] = [:]
    private let logHandler: (String) -> Void

    public init(directoryURL: URL, log: @escaping (String) -> Void = { NSLog("%@", $0) }) throws {
        let manifestURL = directoryURL.appendingPathComponent("manifest.json", isDirectory: false)
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            throw BeModScriptRuntimeError.missingFile("manifest.json")
        }
        let data = try Data(contentsOf: manifestURL)
        manifest = try JSONDecoder().decode(BeModScriptManifest.self, from: data)
        try manifest.validate()

        let entryURL = directoryURL.appendingPathComponent(manifest.entrypoint, isDirectory: false).standardizedFileURL
        let rootURL = directoryURL.standardizedFileURL
        guard entryURL.path.hasPrefix(rootURL.path + "/") else {
            throw BeModScriptRuntimeError.unsafeEntrypoint
        }
        guard FileManager.default.fileExists(atPath: entryURL.path) else {
            throw BeModScriptRuntimeError.missingFile(manifest.entrypoint)
        }
        guard let context = JSContext() else {
            throw BeModScriptRuntimeError.runtimeUnavailable
        }
        self.context = context
        self.logHandler = log

        context.exceptionHandler = { [weak self] _, exception in
            let message = exception?.toString() ?? "Unknown JavaScript exception"
            self?.state = .failed(message)
        }

        let register: @convention(block) (String, JSValue) -> Void = { [weak self] hook, callback in
            guard let self else { return }
            guard self.manifest.hooks.contains(hook) else {
                self.state = .failed("Undeclared hook: \(hook)")
                return
            }
            self.handlers[hook, default: []].append(callback)
        }
        let logger: @convention(block) (String) -> Void = { [weak self] message in
            self?.logHandler(message)
        }
        context.setObject(register, forKeyedSubscript: "__bemodRegister" as NSString)
        context.setObject(logger, forKeyedSubscript: "__bemodLog" as NSString)
        context.evaluateScript("""
        globalThis.BeMod = Object.freeze({
          on: function(name, callback) {
            if (typeof name !== "string" || typeof callback !== "function") {
              throw new TypeError("BeMod.on expects a hook name and function");
            }
            __bemodRegister(name, callback);
          },
          log: function(message) { __bemodLog(String(message)); }
        });
        """)
        let script = try String(contentsOf: entryURL, encoding: .utf8)
        context.evaluateScript(script, withSourceURL: entryURL)
        if let exception = context.exception {
            let message = exception.toString() ?? "Unknown JavaScript exception"
            state = .failed(message)
            throw BeModScriptRuntimeError.javascriptException(message)
        }
        if case .failed(let message) = state {
            throw BeModScriptRuntimeError.javascriptException(message)
        }
        state = .loaded
    }

    public func enable() {
        guard state == .loaded else { return }
        isEnabled = true
    }

    public func disable() {
        isEnabled = false
    }

    /// Called by the Minecraft adapter on the hook's documented thread.
    /// Only hooks declared by this module are ever dispatched to it.
    @discardableResult
    public func dispatch(hook: String, payload: [String: Any]) -> [Any] {
        guard state == .loaded, isEnabled, manifest.hooks.contains(hook),
              let callbacks = handlers[hook] else { return [] }
        let value = JSValue(object: payload, in: context)
        return callbacks.map { callback in
            callback.call(withArguments: [value as Any])?.toObject() ?? NSNull()
        }
    }
}
