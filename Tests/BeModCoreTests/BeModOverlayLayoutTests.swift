import XCTest
@testable import BeModCore

final class BeModOverlayLayoutTests: XCTestCase {
    func testCollapsedLayoutOnlyExposesFloatingToggle() {
        let layout = BeModOverlayLayout(
            viewport: CGSize(width: 390, height: 844),
            isExpanded: false
        )
        XCTAssertNil(layout.modsFrame)
        XCTAssertNil(layout.settingsFrame)
        XCTAssertEqual(layout.hitTest(layout.toggleFrame.midpoint), .toggleOverlay)
    }

    func testExpandedLayoutPlacesShortcutsAtTopRight() {
        let layout = BeModOverlayLayout(
            viewport: CGSize(width: 390, height: 844),
            safeInsets: .init(top: 48, right: 0, bottom: 24),
            isExpanded: true
        )
        XCTAssertNotNil(layout.modsFrame)
        XCTAssertNotNil(layout.settingsFrame)
        XCTAssertEqual(layout.hitTest(layout.modsFrame!.midpoint), .mods)
        XCTAssertEqual(layout.hitTest(layout.settingsFrame!.midpoint), .settings)
    }

    func testTouchOutsideControlsPassesThrough() {
        let layout = BeModOverlayLayout(
            viewport: CGSize(width: 390, height: 844),
            isExpanded: true
        )
        XCTAssertNil(layout.hitTest(CGPoint(x: 180, y: 400)))
    }

    func testControlsRespectSafeInsetsAndScale() {
        let normal = BeModOverlayLayout(
            viewport: CGSize(width: 390, height: 844),
            safeInsets: .init(top: 50, right: 20, bottom: 30),
            scale: .medium,
            isExpanded: true
        )
        let large = BeModOverlayLayout(
            viewport: CGSize(width: 390, height: 844),
            safeInsets: .init(top: 50, right: 20, bottom: 30),
            scale: .large,
            isExpanded: true
        )
        XCTAssertEqual(normal.toggleFrame.width, 48)
        XCTAssertEqual(large.toggleFrame.width, 56)
        XCTAssertGreaterThanOrEqual(normal.toggleFrame.maxX, large.toggleFrame.maxX)
    }
}

private extension CGRect {
    var midpoint: CGPoint { CGPoint(x: midX, y: midY) }
}
