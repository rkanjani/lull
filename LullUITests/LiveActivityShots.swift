import XCTest

/// TEMPORARY (scratch branch only): screenshots of the Live Activity in the Dynamic Island, expanded, and on the
/// Lock Screen. Runs only with a folder: `TEST_RUNNER_WIDGET_SHOTS_DIR=<folder>`.
final class LiveActivityShots: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var folder: URL!

    override func setUpWithError() throws {
        let path = ProcessInfo.processInfo.environment["WIDGET_SHOTS_DIR"]
        try XCTSkipUnless(path != nil, "No screenshot folder given")
        folder = URL(fileURLWithPath: path!)
        continueAfterFailure = true
    }

    private func capture(_ name: String) throws {
        sleep(1)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }

    private func island() -> XCUIElement? {
        let pattern = ".*\\b(Cooling|Heating|Turbo heating|Gently heating|Drying|Paused)\\b.*"
        return springboard.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", pattern))
            .allElementsBoundByIndex.first { $0.frame.minY < 80 && $0.frame.height < 80 }
    }

    func testLiveActivity() throws {
        // Launched as LiveActivityTests launches it, and a night started fresh, as that test does.
        app.launch()
        app.tabBars.buttons["Schedule"].tap()
        if app.buttons["End Night"].waitForExistence(timeout: 3) {
            app.buttons["End Night"].tap()
            sleep(3)
        }
        let start = app.buttons["Start Night"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: start)
        waitForExpectations(timeout: 15)
        start.tap()
        XCTAssertTrue(app.buttons["End Night"].waitForExistence(timeout: 10))
        sleep(2)
        try capture("ios-07-app-night-running")

        XCUIDevice.shared.press(.home)
        var found: XCUIElement?
        for _ in 0..<20 where found == nil { found = island(); if found == nil { sleep(1) } }
        sleep(2)
        try capture("ios-08-live-activity-dynamic-island")

        if let found {
            found.press(forDuration: 1.2)
            sleep(2)
            try capture("ios-09-live-activity-expanded")
            XCUIDevice.shared.press(.home)
            sleep(1)
        }

        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        sleep(2)
        // Wake the screen without unlocking it.
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        sleep(3)
        try capture("ios-10-live-activity-lock-screen")

        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        if app.buttons["End Night"].waitForExistence(timeout: 5) { app.buttons["End Night"].tap() }
    }
}
