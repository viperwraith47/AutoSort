import XCTest

/// Shared plumbing for the UI tests.
///
/// Every test gets its own storage directory and its own disposable folders, so
/// tests never read or write the real rules, activity, bookmarks, or Downloads.
@MainActor
class AutoSortUITestCase: XCTestCase {
    private(set) var sandboxRoot: URL!
    private(set) var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        sandboxRoot = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("AutoSortUITests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: sandboxRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let app { app.terminate() }
        if let sandboxRoot { try? FileManager.default.removeItem(at: sandboxRoot) }
    }

    func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AutoSortStorageDirectory", storageDirectory.path]
        app.launch()
        self.app = app
        return app
    }

    var storageDirectory: URL {
        sandboxRoot.appendingPathComponent("AppSupport", isDirectory: true)
    }

    func makeFolder(_ name: String) throws -> URL {
        let url = sandboxRoot.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func onboardingWindow() -> XCUIElement {
        app.windows["Set up AutoSort"]
    }

    func menuBarItem() -> XCUIElement {
        let named = app.statusItems["AutoSort"]
        return named.exists ? named : app.statusItems.firstMatch
    }

    func openMenuBarPopover() {
        let item = menuBarItem()
        XCTAssertTrue(item.waitForExistence(timeout: 15), "Menu bar item should exist")
        item.click()
        XCTAssertTrue(
            app.dialogs.firstMatch.waitForExistence(timeout: 10),
            "The menu bar popover should open"
        )
    }

    func waitUntilEnabled(_ element: XCUIElement, timeout: TimeInterval = 15) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == true"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    func waitForMenuBarText(containing fragment: String, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", fragment, fragment)
        let element = app.descendants(matching: .any).matching(predicate).firstMatch
        return element.waitForExistence(timeout: timeout)
    }
}
