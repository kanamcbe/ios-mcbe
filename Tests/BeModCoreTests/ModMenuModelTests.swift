import XCTest
@testable import BeModCore

final class ModMenuModelTests: XCTestCase {
    func testHomeExposesModsAndSettingsButtonsInOrder() {
        XCTAssertEqual(BeModMenuModel.homeButtons, [.mods, .settings])
        XCTAssertEqual(BeModMenuButton.mods.title, "Mods")
        XCTAssertEqual(BeModMenuButton.settings.title, "Settings")
    }

    func testModsButtonOpensModsPage() {
        var menu = BeModMenuModel()
        menu.activate(.mods)
        XCTAssertEqual(menu.page, .mods)
    }

    func testSettingsButtonOpensSettingsPage() {
        var menu = BeModMenuModel()
        menu.activate(.settings)
        XCTAssertEqual(menu.page, .settings)
    }

    func testGoHomeReturnsToHomePage() {
        var menu = BeModMenuModel()
        menu.activate(.settings)
        menu.goHome()
        XCTAssertEqual(menu.page, .home)
    }
}
