import XCTest

final class CP4DemoFlowUITests: XCTestCase {
    private let saleDraftID = "71000000-0000-0000-0000-000000000002"

    @MainActor
    func testPendingSaleMovesToConfirmedAfterHumanReview() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SEKEBUN_PREVIEW_SCREEN"] = "inbox"
        app.launch()

        XCTAssertTrue(app.staticTexts["Pending review"].waitForExistence(timeout: 8))
        let pendingRow = app.buttons["inbox-pending-draft-\(saleDraftID)"]
        XCTAssertTrue(pendingRow.waitForExistence(timeout: 4))
        try capture("inbox-pending")

        pendingRow.tap()
        let confirmButton = app.buttons["confirm-activity-button"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 4))
        try capture("inbox-review-sale")

        confirmButton.tap()
        let confirmedRow = app.otherElements["inbox-confirmed-draft-\(saleDraftID)"].firstMatch
        XCTAssertTrue(confirmedRow.waitForExistence(timeout: 6))
        try capture("inbox-confirmed")
    }

    @MainActor
    func testSampleExtractionTheaterAndConfirmationCascade() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SEKEBUN_PREVIEW_SCREEN"] = "today"
        app.launch()

        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        settings.tap()

        let sample = app.buttons["Try a sample report"]
        XCTAssertTrue(sample.waitForExistence(timeout: 4))
        sample.tap()

        let review = app.buttons["capture-review-button"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        review.tap()

        let confirm = app.buttons["confirm-activity-button"]
        // XCUITest waits for the deterministic theater animation to become idle,
        // so the theater itself is verified from the checkpoint recording while
        // automation asserts the real review and persisted cascade endpoints.
        XCTAssertTrue(confirm.waitForExistence(timeout: 8))
        try capture("sample-review", directoryVariable: "CP5_SCREENSHOT_DIR")
        confirm.tap()

        let toast = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "added to July")
        ).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        try capture("confirmation-cascade-toast", directoryVariable: "CP5_SCREENSHOT_DIR")
    }

    @MainActor
    private func capture(_ name: String, directoryVariable: String = "CP4_SCREENSHOT_DIR") throws {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let directory = ProcessInfo.processInfo.environment[directoryVariable] else { return }
        let url = URL(fileURLWithPath: directory, isDirectory: true)
            .appendingPathComponent("\(name).png")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: url, options: .atomic)
    }
}
