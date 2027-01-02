import XCTest
import BeModBootstrapEntry
import BeModHostBridgeTestSupport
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

    func testHostAdapterRegistrationRejectsMissingTable() {
        XCTAssertEqual(
            BeModRegisterHostBridgeV1(nil),
            Int32(BEMOD_BRIDGE_INVALID_ARGUMENT)
        )
    }

    func testMockHostBridgeProvidesValidatedMetadata() {
        let bridge = BeModTestMockHostBridgeV1()
        var info = BeModHostInfoV1()
        XCTAssertEqual(
            BeModHostBridgeQueryHostInfoV1(bridge, &info),
            Int32(BEMOD_BRIDGE_OK)
        )
        XCTAssertEqual(info.abi_major, UInt16(BEMOD_HOST_BRIDGE_ABI_MAJOR))
        XCTAssertEqual(info.platform, 1)
        XCTAssertEqual(info.architecture, 1)
        XCTAssertNotEqual(info.capabilities & UInt64(BEMOD_CAP_GAME_SNAPSHOT), UInt64(0))
    }

    func testMockHostBridgeProvidesValidatedGameSnapshot() {
        let bridge = BeModTestMockHostBridgeV1()
        var snapshot = BeModGameSnapshotV1()
        XCTAssertEqual(
            bridge?.pointee.get_game_snapshot?(
                bridge?.pointee.host_context,
                &snapshot
            ),
            Int32(BEMOD_BRIDGE_OK)
        )
        XCTAssertEqual(snapshot.phase, UInt32(BEMOD_GAME_PHASE_IN_WORLD))
        XCTAssertEqual(snapshot.monotonic_time_ns, 123456789)
    }

    func testHostBridgeRejectsUnterminatedBuildIdentifier() {
        let bridge = BeModTestMalformedHostBridgeV1()
        var info = BeModHostInfoV1()
        XCTAssertEqual(
            BeModHostBridgeQueryHostInfoV1(bridge, &info),
            Int32(BEMOD_BRIDGE_INVALID_ARGUMENT)
        )
        XCTAssertEqual(info.struct_size, 0)
    }

    func testRuntimeClientReportsAdapterNotReady() {
        XCTAssertThrowsError(try BeModHostBridgeClient.hostInfo()) { error in
            XCTAssertEqual(
                error as? BeModHostBridgeClientError,
                .adapterNotReady
            )
        }
    }

    func testRuntimeClientReportsSnapshotAdapterNotReady() {
        XCTAssertThrowsError(try BeModHostBridgeClient.gameSnapshot()) { error in
            XCTAssertEqual(
                error as? BeModHostBridgeClientError,
                .adapterNotReady
            )
        }
    }

    func testBootstrapInitializesAndIsIdempotent() {
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
        XCTAssertEqual(BeModInitialize(), 1)
        XCTAssertEqual(BeModGetStatus(), 1)
    }
}
