import XCTest

/// End-to-end checks for the evidence flow and the overhauled screen structure.
///
/// These assert behaviour and hierarchy — that a decision leads Today, that capture
/// verbs stay out of the output screens, and that confirming evidence moves it into
/// the ledger — rather than pinning exact wording.
final class CP4DemoFlowUITests: XCTestCase {
    private let saleDraftID = "71000000-0000-0000-0000-000000000002"
    private let demoFarmID = "10000000-0000-0000-0000-000000000001"

    @MainActor
    func testPendingSaleMovesToConfirmedAfterHumanReview() throws {
        let app = launch(screen: "inbox")

        XCTAssertTrue(app.staticTexts["NEEDS YOUR DECISION"].waitForExistence(timeout: 10))
        let pendingRow = app.buttons["inbox-pending-draft-\(saleDraftID)"]
        XCTAssertTrue(pendingRow.waitForExistence(timeout: 5))
        let durianRow = app.buttons["inbox-pending-draft-71000000-0000-0000-0000-000000000004"]
        XCTAssertTrue(durianRow.exists)
        XCTAssertTrue(durianRow.label.contains("Durian observation"))
        try capture("inbox-pending")

        pendingRow.tap()
        let confirmButton = app.buttons["confirm-activity-button"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 5))

        // Review is a comparison: the source verbatim, then the proposed record.
        XCTAssertTrue(
            app.descendants(matching: .any)["review-source-section"].firstMatch
                .waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.descendants(matching: .any)["review-proposal-section"].firstMatch.exists)

        let sourceButton = app.buttons["view-full-source-button"]
        XCTAssertTrue(sourceButton.exists)
        sourceButton.tap()
        let fullSource = app.staticTexts["full-source-text"]
        XCTAssertTrue(fullSource.waitForExistence(timeout: 3))
        XCTAssertTrue(fullSource.label.contains("Jual 1,850 kg TBS"))
        app.buttons["Done"].tap()

        // A correct proposal is confirmable without opening a single field: the record,
        // its arithmetic, and its destination are all on the receipt.
        let summary = app.descendants(matching: .any)["review-proposal-summary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 3))
        let saleMetric = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Rp2,350/kg")
        ).firstMatch
        XCTAssertTrue(saleMetric.waitForExistence(timeout: 3))
        XCTAssertTrue(saleMetric.label.contains("1,850 kg"))
        XCTAssertTrue(saleMetric.label.contains("Unpaid"))
        XCTAssertTrue(app.buttons["review-adjust-toggle"].exists)
        try capture("inbox-review-sale")

        confirmButton.tap()
        let confirmedRow = app.descendants(matching: .any)["inbox-confirmed-draft-\(saleDraftID)"].firstMatch
        XCTAssertTrue(confirmedRow.waitForExistence(timeout: 8))
        try capture("inbox-confirmed")
    }

    @MainActor
    func testReviewHierarchyRemainsReadableWithAccessibilitySizeAndReduceMotion() throws {
        let app = launch(
            screen: "inbox",
            extraArguments: [
                "-UIPreferredContentSizeCategory",
                "UICTContentSizeCategoryAccessibilityXXXL",
                "-UIAccessibilityReduceMotion",
                "YES"
            ]
        )

        let pendingRow = app.buttons["inbox-pending-draft-\(saleDraftID)"]
        XCTAssertTrue(pendingRow.waitForExistence(timeout: 10))
        pendingRow.tap()

        XCTAssertTrue(app.buttons["view-full-source-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["review-proposal-section"].firstMatch.exists)
        XCTAssertTrue(
            app.descendants(matching: .any)["review-proposal-summary"].firstMatch
                .waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.buttons["file-only-button"].exists)
        XCTAssertTrue(app.buttons["confirm-activity-button"].exists)
    }

    /// The ledger folders are the reason the Inbox can answer questions the flat
    /// chronological list could not.
    @MainActor
    func testInboxFilesRecordsIntoLedgerFoldersWithMonthTotals() throws {
        let app = launch(screen: "inbox")

        let costs = app.buttons["ledger-folder-costs"]
        XCTAssertTrue(costs.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ledger-folder-sales"].exists)
        XCTAssertTrue(app.buttons["ledger-folder-harvests"].exists)
        try capture("inbox-ledger-folders")

        costs.tap()
        XCTAssertTrue(app.navigationBars["Costs"].waitForExistence(timeout: 5))
        // Month sections carry their own running total.
        XCTAssertTrue(app.staticTexts["JULY"].waitForExistence(timeout: 5))
        try capture("inbox-costs-folder")
    }

    @MainActor
    func testSampleExtractionAndConfirmationCascade() throws {
        let app = launch(screen: "kebun")

        // Settings now lives inside the farm menu rather than as its own control.
        let farmSelector = app.buttons["active-farm-selector"]
        XCTAssertTrue(farmSelector.waitForExistence(timeout: 10))
        farmSelector.tap()

        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()

        let sample = app.buttons["Try a sample report"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5))
        sample.tap()

        let review = app.buttons["capture-review-button"]
        XCTAssertTrue(review.waitForExistence(timeout: 6))
        review.tap()

        let confirm = app.buttons["confirm-activity-button"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["extraction-processing-status"].exists)
        XCTAssertTrue(app.staticTexts["Jual 1,850 kg TBS @ Rp 2.350. Pembayaran belum masuk."].exists)
        XCTAssertFalse(app.staticTexts["Arabica coffee"].exists)
        try capture("sample-review", directoryVariable: "CP5_SCREENSHOT_DIR")
        confirm.tap()

        let receipt = app.descendants(matching: .any)["confirmation-receipt"]
        XCTAssertTrue(receipt.waitForExistence(timeout: 6))
        XCTAssertTrue(receipt.label.contains("Sale saved to Oil palm"))
        try capture("confirmation-cascade-toast", directoryVariable: "CP5_SCREENSHOT_DIR")
    }

    /// One component owns the attention list, and the shell chrome is identical on
    /// every tab — including Today, which previously had none.
    @MainActor
    func testTodayLeadsWithOneDecisionStackAndConsistentChrome() throws {
        let app = launch(screen: "today", activeFarm: true)

        let stack = app.descendants(matching: .any)["today-decision-stack"]
        XCTAssertTrue(stack.waitForExistence(timeout: 10))

        // The lead decision sits above everything else on the screen.
        let lead = app.descendants(matching: .any)["today-lead-decision"].firstMatch
        XCTAssertTrue(lead.waitForExistence(timeout: 5))

        // Chrome: farm switcher on Today, Record as the detached circle, four tabs.
        XCTAssertTrue(app.buttons["global-capture-button"].exists)
        XCTAssertTrue(app.buttons["active-farm-selector"].exists)
        XCTAssertTrue(app.buttons["shell-tab-today"].exists)
        XCTAssertTrue(app.buttons["shell-tab-farm"].exists)
        XCTAssertTrue(app.buttons["shell-tab-inbox"].exists)
        XCTAssertTrue(app.buttons["shell-tab-chat"].exists)
        XCTAssertTrue(app.buttons["today-mark-paid"].exists)

        // Capture verbs never appear as dashboard tiles, and Collect is banned.
        XCTAssertFalse(app.buttons["today-capture-action"].exists)
        XCTAssertFalse(app.buttons["today-monthly-review-action"].exists)
        XCTAssertFalse(app.staticTexts["Arabica coffee"].exists)
        XCTAssertFalse(app.staticTexts["Rice"].exists)
        XCTAssertFalse(app.staticTexts["Collect"].exists)
        try capture("today-reference-light", directoryVariable: "TODAY_SCREENSHOT_DIR")
    }

    @MainActor
    func testTodayHierarchyAtLargeTypeInDarkAppearance() throws {
        let app = launch(
            screen: "today",
            activeFarm: true,
            extraArguments: [
                "-UIUserInterfaceStyle",
                "Dark",
                "-UIPreferredContentSizeCategory",
                "UICTContentSizeCategoryAccessibilityXL"
            ]
        )

        XCTAssertTrue(
            app.descendants(matching: .any)["today-decision-stack"].waitForExistence(timeout: 10)
        )
        try capture("today-reference-dark-large", directoryVariable: "TODAY_SCREENSHOT_DIR")
    }

    /// The Farm tab observes; it must not offer capture verbs.
    @MainActor
    func testFarmShowsOnlyPalmThenDurianAndNoCaptureVerbs() throws {
        let app = launch(screen: "kebun")

        let palm = app.buttons["crop-card-sawit"]
        let durian = app.buttons["crop-card-durian"]
        XCTAssertTrue(palm.waitForExistence(timeout: 10))
        XCTAssertTrue(durian.waitForExistence(timeout: 5))
        XCTAssertLessThan(palm.frame.minY, durian.frame.minY)
        XCTAssertFalse(app.buttons["crop-card-kopi"].exists)
        XCTAssertFalse(app.buttons["crop-card-padi"].exists)
        try capture("farm-cards")

        // Recording from a card is the one input verb the output screens keep, because
        // it carries a crop the global capture button cannot know about.
        XCTAssertTrue(app.buttons["crop-record-sawit"].exists)
        XCTAssertTrue(app.buttons["crop-record-durian"].exists)

        palm.tap()
        XCTAssertTrue(app.navigationBars["Oil palm"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["crop-mark-paid"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Mark sale paid"].exists)
        XCTAssertTrue(app.buttons["global-capture-button"].exists)
        try capture("crop-detail-palm")
    }

    @MainActor
    func testFarmChangeClearsPriorChatContext() throws {
        let app = launch(screen: "chat")

        let questionField = app.descendants(matching: .any)["chat-input"].firstMatch
        XCTAssertTrue(questionField.waitForExistence(timeout: 10))
        questionField.tap()
        questionField.typeText("What needs attention?")
        app.buttons["chat-send-button"].tap()

        let provenance = app.descendants(matching: .any)["chat-provenance"].firstMatch
        XCTAssertTrue(provenance.waitForExistence(timeout: 5))
        XCTAssertTrue(provenance.label.contains("From your farm records"))

        app.buttons["shell-tab-today"].tap()
        let selector = app.buttons["active-farm-selector"]
        XCTAssertTrue(selector.waitForExistence(timeout: 5))
        selector.tap()
        let noActiveFarm = app.buttons["No active farm"]
        XCTAssertTrue(noActiveFarm.waitForExistence(timeout: 5))
        noActiveFarm.tap()

        app.buttons["shell-tab-chat"].tap()
        XCTAssertTrue(app.staticTexts["Select a farm"].waitForExistence(timeout: 5))
        XCTAssertFalse(provenance.exists)
    }

    // MARK: - Support

    @MainActor
    private func launch(
        screen: String,
        activeFarm: Bool = false,
        extraArguments: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launchArguments.append(contentsOf: extraArguments)
        if activeFarm {
            app.launchArguments.append(contentsOf: ["-sekebun.active-farm-id", demoFarmID])
        }
        app.launchEnvironment["SEKEBUN_PREVIEW_SCREEN"] = screen
        app.launch()
        if !activeFarm { selectDemoFarm(in: app) }
        return app
    }

    @MainActor
    private func selectDemoFarm(in app: XCUIApplication) {
        let selector = app.buttons["active-farm-selector"]
        if !selector.waitForExistence(timeout: 3) {
            app.buttons["shell-tab-today"].tap()
        }
        XCTAssertTrue(app.buttons["active-farm-selector"].waitForExistence(timeout: 10))
        guard app.buttons["active-farm-selector"].label.contains("Select farm") else { return }

        selector.tap()
        let demoFarm = app.buttons["Kebun Keluarga"]
        XCTAssertTrue(demoFarm.waitForExistence(timeout: 5))
        demoFarm.tap()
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
