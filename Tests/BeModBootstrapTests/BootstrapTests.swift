import XCTest
@testable import BeModBootstrap

final class BootstrapTests: XCTestCase {
    func testBootstrapInitializesAndIsIdempotent() {
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
    }
}
