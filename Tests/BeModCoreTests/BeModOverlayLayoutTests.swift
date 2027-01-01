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

    func testCompactLandscapeLayoutKeepsControlsInsideSafeViewport() {
        let layout = BeModOverlayLayout(
            viewport: CGSize(width: 180, height: 90),
            safeInsets: .init(top: 20, right: 12, bottom: 18, left: 12),
            scale: .large,
            isExpanded: true
        )

        let safeBounds = CGRect(x: 12, y: 20, width: 156, height: 52)
        let frames = [layout.modsFrame!, layout.settingsFrame!, layout.toggleFrame]
        for frame in frames {
            XCTAssertGreaterThanOrEqual(frame.minX, safeBounds.minX)
            XCTAssertGreaterThanOrEqual(frame.minY, safeBounds.minY)
            XCTAssertLessThanOrEqual(frame.maxX, safeBounds.maxX)
            XCTAssertLessThanOrEqual(frame.maxY, safeBounds.maxY)
        }
        XCTAssertFalse(overlaps(layout.modsFrame!, layout.settingsFrame!))
        XCTAssertFalse(overlaps(layout.modsFrame!, layout.toggleFrame))
        XCTAssertFalse(overlaps(layout.settingsFrame!, layout.toggleFrame))
    }

    func testTinyAndZeroSizedViewportsNeverProduceNegativeFrames() {
        for viewport in [CGSize(width: 40, height: 30), .zero] {
            let layout = BeModOverlayLayout(
                viewport: viewport,
                safeInsets: .init(top: 50, right: 50, bottom: 50, left: 50),
                scale: .large,
                isExpanded: true
            )
            let frames = [layout.modsFrame!, layout.settingsFrame!, layout.toggleFrame]
            for frame in frames {
                XCTAssertGreaterThanOrEqual(frame.width, 0)
                XCTAssertGreaterThanOrEqual(frame.height, 0)
                XCTAssertGreaterThanOrEqual(frame.minX, 0)
                XCTAssertGreaterThanOrEqual(frame.minY, 0)
                XCTAssertLessThanOrEqual(frame.maxX, max(0, viewport.width))
                XCTAssertLessThanOrEqual(frame.maxY, max(0, viewport.height))
            }
        }
    }
}

private extension CGRect {
    var midpoint: CGPoint { CGPoint(x: midX, y: midY) }
}


private func overlaps(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
    lhs.minX < rhs.maxX && lhs.maxX > rhs.minX &&
    lhs.minY < rhs.maxY && lhs.maxY > rhs.minY
}
