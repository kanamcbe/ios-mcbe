import XCTest
@testable import BeModCore

final class BeModSettingsTests: XCTestCase {
    func testDefaultSettingsAreConservativeAndUsable() {
        let settings = BeModSettings.defaults
        XCTAssertTrue(settings.showMenuShortcut)
        XCTAssertFalse(settings.reopenLastPage)
        XCTAssertEqual(settings.menuScale, .medium)
        XCTAssertEqual(settings.logLevel, .info)
        XCTAssertTrue(settings.saveDiagnosticLog)
    }

    func testSettingsRoundTripThroughCodable() throws {
        let original = BeModSettings(
            showMenuShortcut: false,
            reopenLastPage: true,
            menuScale: .large,
            logLevel: .debug,
            saveDiagnosticLog: false
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BeModSettings.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testSettingsSectionsHaveStableDisplayTitles() {
        XCTAssertEqual(
            BeModSettingsSection.allCases.map(\.title),
            ["General", "Interface", "Diagnostics"]
        )
    }
}
