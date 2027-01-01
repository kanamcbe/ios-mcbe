import XCTest
@testable import BeModCore

final class ModManifestTests: XCTestCase {
    func testValidManifestPassesValidation() {
        let manifest = ModManifest(
            identifier: "example.minimap",
            name: "Example Minimap",
            version: "1.0.0",
            apiVersion: "1",
            kind: .bedrockAddon,
            entrypoint: "Contents/main.json"
        )

        XCTAssertTrue(manifest.isValid)
        XCTAssertTrue(manifest.validationErrors().isEmpty)
    }

    func testRejectsInvalidIdentifier() {
        let manifest = ModManifest(
            identifier: "../escape",
            name: "Example",
            version: "1.0.0",
            apiVersion: "1",
            kind: .wasm
        )

        XCTAssertEqual(manifest.validationErrors(), [.invalidIdentifier])
    }

    func testRejectsUnsupportedFormatVersion() {
        let manifest = ModManifest(
            formatVersion: 99,
            identifier: "example.mod",
            name: "Example",
            version: "1.0.0",
            apiVersion: "1",
            kind: .resourcePack
        )

        XCTAssertEqual(manifest.validationErrors(), [.unsupportedFormatVersion(99)])
    }

    func testRejectsUnsafeEntrypoint() {
        let manifest = ModManifest(
            identifier: "example.mod",
            name: "Example",
            version: "1.0.0",
            apiVersion: "1",
            kind: .wasm,
            entrypoint: "../outside.wasm"
        )

        XCTAssertEqual(manifest.validationErrors(), [.unsafeEntrypoint])
    }

    func testManifestRoundTripsThroughJSON() throws {
        let manifest = ModManifest(
            identifier: "example.mod",
            name: "Example",
            version: "1.0.0",
            apiVersion: "1",
            kind: .javaBridge
        )

        let data = try JSONEncoder().encode(manifest)
        let decoded = try JSONDecoder().decode(ModManifest.self, from: data)

        XCTAssertEqual(decoded, manifest)
    }

    func testValidatedDecoderAcceptsValidManifest() throws {
        let json = """
        {"identifier":"example.mod","name":"Example","version":"1.0.0","apiVersion":"1","kind":"wasm"}
        """
        let manifest = try ModManifest.decodeValidated(from: Data(json.utf8))
        XCTAssertEqual(manifest.identifier, "example.mod")
    }

    func testValidatedDecoderRejectsUnsafeManifest() throws {
        let json = """
        {"identifier":"../escape","name":"Example","version":"1.0.0","apiVersion":"1","kind":"wasm"}
        """
        XCTAssertThrowsError(try ModManifest.decodeValidated(from: Data(json.utf8))) { error in
            XCTAssertEqual(error as? ManifestDecodingError, .validationFailed([.invalidIdentifier]))
        }
    }
}
