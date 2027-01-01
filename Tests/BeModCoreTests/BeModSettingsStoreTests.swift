import XCTest
@testable import BeModCore

final class BeModSettingsStoreTests: XCTestCase {
    func testMissingSettingsUseDefaults() {
        let suite = "BeModSettingsStoreTests.missing"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = BeModSettingsStore(defaults: defaults)
        XCTAssertEqual(store.load(), .defaults)
        defaults.removePersistentDomain(forName: suite)
    }

    func testSavedSettingsCanBeLoaded() throws {
        let suite = "BeModSettingsStoreTests.roundtrip"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = BeModSettingsStore(defaults: defaults)
        let expected = BeModSettings(
            showMenuShortcut: false,
            reopenLastPage: true,
            menuScale: .large,
            logLevel: .debug,
            saveDiagnosticLog: false
        )

        try store.save(expected)
        XCTAssertEqual(store.load(), expected)
        store.reset()
        XCTAssertEqual(store.load(), .defaults)
        defaults.removePersistentDomain(forName: suite)
    }
}
