import XCTest
@testable import BeModCore

final class BeModOverlayModelTests: XCTestCase {
    func testStartsCollapsedAndShowsNoPageShortcuts() {
        let overlay = BeModOverlayModel()
        XCTAssertFalse(overlay.isExpanded)
        XCTAssertEqual(overlay.visibleActions, [])
        XCTAssertTrue(overlay.toggleIsVisible)
    }

    func testToggleExpandsAndCollapsesOverlay() {
        var overlay = BeModOverlayModel()
        XCTAssertNil(overlay.activate(.toggleOverlay))
        XCTAssertTrue(overlay.isExpanded)
        XCTAssertEqual(overlay.visibleActions, [.mods, .settings])

        XCTAssertNil(overlay.activate(.toggleOverlay))
        XCTAssertFalse(overlay.isExpanded)
        XCTAssertEqual(overlay.visibleActions, [])
    }

    func testPageShortcutsNavigateOnlyWhenExpanded() {
        var overlay = BeModOverlayModel()
        XCTAssertNil(overlay.activate(.mods))
        XCTAssertNil(overlay.activate(.settings))

        _ = overlay.activate(.toggleOverlay)
        XCTAssertEqual(overlay.activate(.mods), .mods)
        XCTAssertEqual(overlay.activate(.settings), .settings)
    }

    func testGameplayTouchesPassThrough() {
        let overlay = BeModOverlayModel()
        XCTAssertFalse(overlay.routesTouch(to: nil))
        XCTAssertTrue(overlay.routesTouch(to: .toggleOverlay))
        XCTAssertFalse(overlay.routesTouch(to: .mods))

        var expanded = overlay
        _ = expanded.activate(.toggleOverlay)
        XCTAssertTrue(expanded.routesTouch(to: .mods))
        XCTAssertTrue(expanded.routesTouch(to: .settings))
        XCTAssertFalse(expanded.routesTouch(to: nil))
    }
}
