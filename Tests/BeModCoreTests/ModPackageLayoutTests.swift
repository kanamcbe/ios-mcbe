import XCTest
@testable import BeModCore

final class ModPackageLayoutTests: XCTestCase {
    private func manifest(entrypoint: String? = "main.js") -> ModManifest {
        ModManifest(
            identifier: "example.test",
            name: "Example",
            version: "1.0.0",
            apiVersion: "1",
            kind: .wasm,
            entrypoint: entrypoint
        )
    }

    func testAcceptsRootManifestAndDeclaredEntrypoint() throws {
        let entries = [
            ModArchiveEntry(path: "manifest.json", compressedSize: 40, uncompressedSize: 40, isDirectory: false),
            ModArchiveEntry(path: "main.js", compressedSize: 20, uncompressedSize: 20, isDirectory: false),
            ModArchiveEntry(path: "assets", compressedSize: 0, uncompressedSize: 0, isDirectory: true),
            ModArchiveEntry(path: "assets/icon.png", compressedSize: 10, uncompressedSize: 10, isDirectory: false)
        ]

        XCTAssertEqual(try ModPackageLayout.validate(entries: entries, manifest: manifest()), entries)
    }

    func testRejectsMissingRootManifest() {
        let entries = [
            ModArchiveEntry(path: "nested/manifest.json", compressedSize: 40, uncompressedSize: 40, isDirectory: false),
            ModArchiveEntry(path: "main.js", compressedSize: 20, uncompressedSize: 20, isDirectory: false)
        ]

        XCTAssertThrowsError(try ModPackageLayout.validate(entries: entries, manifest: manifest())) {
            XCTAssertEqual($0 as? ModPackageLayoutError, .missingRootManifest)
        }
    }

    func testRejectsManifestDirectory() {
        let entries = [
            ModArchiveEntry(path: "manifest.json", compressedSize: 0, uncompressedSize: 0, isDirectory: true),
            ModArchiveEntry(path: "main.js", compressedSize: 20, uncompressedSize: 20, isDirectory: false)
        ]

        XCTAssertThrowsError(try ModPackageLayout.validate(entries: entries, manifest: manifest())) {
            XCTAssertEqual($0 as? ModPackageLayoutError, .manifestIsDirectory)
        }
    }

    func testRejectsMissingEntrypoint() {
        let entries = [
            ModArchiveEntry(path: "manifest.json", compressedSize: 40, uncompressedSize: 40, isDirectory: false)
        ]

        XCTAssertThrowsError(try ModPackageLayout.validate(entries: entries, manifest: manifest())) {
            XCTAssertEqual($0 as? ModPackageLayoutError, .missingEntrypoint("main.js"))
        }
    }

    func testRejectsEntrypointDirectory() {
        let entries = [
            ModArchiveEntry(path: "manifest.json", compressedSize: 40, uncompressedSize: 40, isDirectory: false),
            ModArchiveEntry(path: "main.js", compressedSize: 0, uncompressedSize: 0, isDirectory: true)
        ]

        XCTAssertThrowsError(try ModPackageLayout.validate(entries: entries, manifest: manifest())) {
            XCTAssertEqual($0 as? ModPackageLayoutError, .entrypointIsDirectory("main.js"))
        }
    }

    func testAllowsMetadataOnlyManifestWithoutEntrypoint() throws {
        let entries = [
            ModArchiveEntry(path: "manifest.json", compressedSize: 40, uncompressedSize: 40, isDirectory: false)
        ]

        XCTAssertNoThrow(try ModPackageLayout.validate(entries: entries, manifest: manifest(entrypoint: nil)))
    }
}
