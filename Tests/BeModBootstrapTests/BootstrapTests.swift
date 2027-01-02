import XCTest
import BeModBootstrapEntry
@testable import BeModBootstrap

final class BootstrapTests: XCTestCase {
    func testHostBridgeRejectsMissingTable() {
        XCTAssertEqual(
            BeModHostBridgeValidateV1(nil),
            Int32(BEMOD_BRIDGE_INVALID_ARGUMENT)
        )
    }

    func testHostBridgeQueryRejectsMissingOutput() {
        XCTAssertEqual(
            BeModHostBridgeQueryHostInfoV1(nil, nil),
            Int32(BEMOD_BRIDGE_INVALID_ARGUMENT)
        )
    }

    func testBootstrapInitializesAndIsIdempotent() {
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
    }
}
