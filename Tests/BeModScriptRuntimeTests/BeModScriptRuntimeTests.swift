import Foundation
import XCTest
import BeModScriptRuntime

final class BeModScriptRuntimeTests: XCTestCase {
    private func makeModule(manifest: String, script: String) throws -> BeModScriptModule {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("bemod-script-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(manifest.utf8).write(to: directory.appendingPathComponent("manifest.json"))
        try Data(script.utf8).write(to: directory.appendingPathComponent("main.js"))
        return try BeModScriptModule(directoryURL: directory)
    }

    func testLoadsFileModuleAndDispatchesDeclaredHook() throws {
        let module = try makeModule(
            manifest: """
            {"formatVersion":1,"identifier":"example.culling","name":"Culling","version":"1.0","apiVersion":"1","runtime":"javascriptcore","entrypoint":"main.js","hooks":["minecraft.entity.should_render"]}
            """,
            script: """
            BeMod.on("minecraft.entity.should_render", function(entity) {
              return entity.visible === true;
            });
            """
        )

        XCTAssertEqual(module.state, .loaded)
        XCTAssertFalse(module.isEnabled)
        module.enable()
        XCTAssertTrue(module.isEnabled)
        let visible = module.dispatch(
            hook: "minecraft.entity.should_render",
            payload: ["visible": true]
        )
        let hidden = module.dispatch(
            hook: "minecraft.entity.should_render",
            payload: ["visible": false]
        )
        XCTAssertEqual(visible.first as? Bool, true)
        XCTAssertEqual(hidden.first as? Bool, false)
    }

    func testRejectsPathTraversalEntrypoint() throws {
        let manifest = BeModScriptManifest(
            identifier: "example.bad",
            name: "Bad",
            version: "1",
            entrypoint: "../outside.js",
            hooks: []
        )
        XCTAssertThrowsError(try manifest.validate()) { error in
            XCTAssertEqual(error as? BeModScriptRuntimeError, .unsafeEntrypoint)
        }
    }

    func testRejectsUndeclaredHookRegistration() {
        XCTAssertThrowsError(try makeModule(
            manifest: """
            {"formatVersion":1,"identifier":"example.bad","name":"Bad","version":"1","apiVersion":"1","runtime":"javascriptcore","entrypoint":"main.js","hooks":[]}
            """,
            script: """
            BeMod.on("minecraft.entity.should_render", function() { return false; });
            """
        ))
    }
}
