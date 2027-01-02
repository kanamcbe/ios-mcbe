import XCTest
@testable import BeModCore

final class BeModCapabilityRegistryTests: XCTestCase {
    private final class Provider: BeModCapabilityProvider {
        let descriptor: BeModCapabilityDescriptor
        var availability: BeModCapabilityAvailability

        init(
            _ id: String,
            version: String = "1.0.0",
            availability: BeModCapabilityAvailability = .available,
            permissions: Set<String> = []
        ) throws {
            descriptor = BeModCapabilityDescriptor(
                id: try BeModCapabilityID(id),
                version: BeModAPIVersion(version)!,
                summary: "Test provider",
                requiredPermissions: permissions
            )
            self.availability = availability
        }
    }

    func testIdentifierValidation() throws {
        XCTAssertNoThrow(try BeModCapabilityID("world.read"))
        XCTAssertThrowsError(try BeModCapabilityID("../world"))
        XCTAssertThrowsError(try BeModCapabilityID("World.Read"))
    }

    func testSemanticVersionCompatibility() {
        let provided = BeModAPIVersion("1.3.0")!
        XCTAssertTrue(provided.satisfies(BeModAPIVersion("1.2")!))
        XCTAssertFalse(provided.satisfies(BeModAPIVersion("2.0")!))
        XCTAssertFalse(BeModAPIVersion("1.1")!.satisfies(BeModAPIVersion("1.2")!))
    }

    func testRegisterDiscoverAndUnregisterProvider() throws {
        let registry = BeModCapabilityRegistry()
        let provider = try Provider("diagnostics")
        try registry.register(provider)

        XCTAssertTrue(registry.isAvailable(try BeModCapabilityID("diagnostics")))
        XCTAssertEqual(registry.descriptors().map { $0.id.rawValue }, ["diagnostics"])
        XCTAssertTrue(registry.unregister(try BeModCapabilityID("diagnostics")))
        XCTAssertFalse(registry.isAvailable(try BeModCapabilityID("diagnostics")))
    }

    func testDuplicateProviderIsRejected() throws {
        let registry = BeModCapabilityRegistry()
        try registry.register(Provider("world.read"))
        XCTAssertThrowsError(try registry.register(Provider("world.read"))) { error in
            XCTAssertEqual(
                error as? BeModCapabilityError,
                .duplicateProvider(try! BeModCapabilityID("world.read"))
            )
        }
    }

    func testUnavailableProviderCannotBeRequired() throws {
        let registry = BeModCapabilityRegistry()
        try registry.register(Provider("render", availability: .unavailable(reason: "No renderer adapter")))
        XCTAssertThrowsError(try registry.require(try! BeModCapabilityID("render"))) { error in
            XCTAssertEqual(
                error as? BeModCapabilityError,
                .unsupportedCapability(try! BeModCapabilityID("render"))
            )
        }
    }

    func testMinimumVersionIsEnforced() throws {
        let registry = BeModCapabilityRegistry()
        try registry.register(Provider("player.read", version: "1.1.0"))
        XCTAssertNoThrow(try registry.require(
            try! BeModCapabilityID("player.read"),
            minimumVersion: BeModAPIVersion("1.0")!
        ))
        XCTAssertThrowsError(try registry.require(
            try! BeModCapabilityID("player.read"),
            minimumVersion: BeModAPIVersion("1.2")!
        ))
    }

    func testMissingProviderReturnsExplicitError() throws {
        let registry = BeModCapabilityRegistry()
        let id = try BeModCapabilityID("entity.read")
        XCTAssertThrowsError(try registry.require(id)) { error in
            XCTAssertEqual(error as? BeModCapabilityError, .providerNotFound(id))
        }
    }
}
