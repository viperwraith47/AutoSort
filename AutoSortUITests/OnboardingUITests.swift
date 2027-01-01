import XCTest

/// UI tests run against a Debug build with an isolated storage directory so a
/// test can never see or modify the real rules, activity, or bookmarks.
///
/// They do not bypass folder authorization: a watched folder is only ever
/// obtained through the real system panel.
@MainActor
final class OnboardingUITests: AutoSortUITestCase {
    func testFreshInstallShowsOnboardingWithAllSteps() {
        let app = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20), "First-run window should appear")

        XCTAssertTrue(window.staticTexts["AutoSort"].exists)
        XCTAssertTrue(window.staticTexts["How it works"].exists)
        XCTAssertTrue(window.staticTexts["Why folder access is needed"].exists)
        XCTAssertTrue(window.staticTexts["Create or import rules"].exists)
        XCTAssertTrue(window.staticTexts["What is left alone"].exists)
    }

    func testStartMonitoringIsDisabledUntilAFolderIsChosen() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))

        let start = window.buttons["Start Monitoring"]
        XCTAssertTrue(start.exists)
        XCTAssertFalse(start.isEnabled, "Monitoring must not start without an authorized folder")
        XCTAssertTrue(window.staticTexts["Choose a folder to continue."].exists)
        XCTAssertTrue(window.buttons["Choose Folder…"].isEnabled)
    }

    func testNotNowClosesOnboardingAndLeavesMenuBarItem() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))

        window.buttons["Not Now"].click()
        XCTAssertTrue(window.waitForNonExistence(timeout: 15), "Onboarding should close")

        XCTAssertEqual(app.statusItems.count, 1, "The app must keep exactly one menu bar item")
        XCTAssertTrue(
            menuBarItem().waitForExistence(timeout: 10),
            "The menu bar item must remain so the app is still reachable"
        )
    }

}

@MainActor
final class MenuBarUITests: AutoSortUITestCase {
    func testPopoverShowsStatusAndActions() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))
        window.buttons["Not Now"].click()
        _ = window.waitForNonExistence(timeout: 15)

        openMenuBarPopover()
        XCTAssertTrue(waitForMenuBarText(containing: "Not set up"), "Status must be visible as text")
        XCTAssertTrue(app.buttons["Settings…"].exists)
        XCTAssertTrue(app.buttons["Quit AutoSort"].exists)
        XCTAssertTrue(app.buttons["Pause Monitoring"].exists)
        XCTAssertFalse(
            app.buttons["Scan Watched Folder Now"].isEnabled,
            "Rescan is only meaningful while monitoring"
        )
    }

    func testSettingsOpensWithAllFourTabs() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))
        window.buttons["Not Now"].click()
        _ = window.waitForNonExistence(timeout: 15)

        openMenuBarPopover()
        app.buttons["Settings…"].click()

        let rulesTab = tab(named: "Rules")
        XCTAssertTrue(rulesTab.waitForExistence(timeout: 15), "Settings should open on the Rules tab")
        XCTAssertTrue(tab(named: "Activity").exists)
        XCTAssertTrue(tab(named: "General").exists)
        XCTAssertTrue(tab(named: "Credits").exists)

        tab(named: "Credits").click()
        XCTAssertTrue(
            waitForText(containing: "Tanush Kulkarni"),
            "The author must be credited with a profile link"
        )
        XCTAssertTrue(
            waitForText(containing: "OpenAI's coding agent"),
            "Codex must be credited"
        )
        XCTAssertTrue(waitForText(containing: "MIT"))
    }

    func testRulesTabExplainsPriorityAndRequiresAFolder() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))
        window.buttons["Not Now"].click()
        _ = window.waitForNonExistence(timeout: 15)

        openMenuBarPopover()
        app.buttons["Settings…"].click()
        XCTAssertTrue(tab(named: "Rules").waitForExistence(timeout: 15))

        XCTAssertTrue(
            waitForText(containing: "Source-specific rules always beat"),
            "The priority policy must be explained in the interface"
        )
        XCTAssertFalse(
            app.buttons["Add Rule"].isEnabled,
            "A rule cannot be created before a watched folder is chosen"
        )
    }

    func testGeneralTabShowsPrivacyAndLimitations() {
        _ = launchApp()
        let window = onboardingWindow()
        XCTAssertTrue(window.waitForExistence(timeout: 20))
        window.buttons["Not Now"].click()
        _ = window.waitForNonExistence(timeout: 15)

        openMenuBarPopover()
        app.buttons["Settings…"].click()
        XCTAssertTrue(tab(named: "General").waitForExistence(timeout: 15))
        tab(named: "General").click()

        XCTAssertTrue(waitForText(containing: "no network access"))
        XCTAssertTrue(waitForText(containing: "Limitations"))
    }

    private func tab(named name: String) -> XCUIElement {
        let radio = app.radioButtons[name]
        if radio.exists { return radio }
        return app.buttons[name]
    }

    private func waitForText(containing fragment: String, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", fragment, fragment)
        return app.staticTexts.matching(predicate).firstMatch.waitForExistence(timeout: timeout)
    }
}
