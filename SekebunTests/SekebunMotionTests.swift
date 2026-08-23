import XCTest
@testable import Sekebun

@MainActor
final class SekebunMotionTests: XCTestCase {
    func testNormalPolicyUsesBoundedSemanticMotion() {
        let policy = SekebunMotionPolicy(reduceMotion: false)

        XCTAssertEqual(policy.presentation(for: .feedback), .tintAndScale)
        XCTAssertEqual(policy.presentation(for: .disclosure), .targetedTransition)
        XCTAssertEqual(policy.presentation(for: .continuity), .spatialContinuity)
        XCTAssertEqual(policy.presentation(for: .success), .highlight)
        XCTAssertEqual(policy.presentation(for: .activeWork), .indeterminateProgress)

        XCTAssertTrue((0.120 ... 0.180).contains(policy.duration(for: .feedback)))
        XCTAssertTrue((0.180 ... 0.240).contains(policy.duration(for: .disclosure)))
        XCTAssertTrue((0.280 ... 0.360).contains(policy.duration(for: .continuity)))
    }

    func testReducedMotionPolicyRemovesSpatialAndLoopingPresentation() {
        let policy = SekebunMotionPolicy(reduceMotion: true)

        XCTAssertEqual(policy.presentation(for: .feedback), .tint)
        XCTAssertEqual(policy.presentation(for: .disclosure), .dissolve)
        XCTAssertEqual(policy.presentation(for: .continuity), .staticHighlight)
        XCTAssertEqual(policy.presentation(for: .success), .staticHighlight)
        XCTAssertEqual(policy.presentation(for: .activeWork), .staticStatus)
        XCTAssertTrue(SekebunMotionRole.allCases.allSatisfy {
            !policy.presentation(for: $0).isSpatialOrLooping
        })
    }

    func testUITestTimingOverridePreservesDelayOrder() {
        let production = SekebunPresentationTiming.forLaunch(arguments: [])
        let test = SekebunPresentationTiming.forLaunch(arguments: ["--ui-testing"])

        XCTAssertEqual(production.noticeableWait, .milliseconds(250))
        XCTAssertLessThan(test.noticeableWait, production.noticeableWait)
        XCTAssertLessThan(test.confirmationSettleDelay, test.receiptRevealDelay)
        XCTAssertLessThan(test.receiptRevealDelay, production.receiptRevealDelay)
        XCTAssertLessThan(test.receiptVisibleDuration, production.receiptVisibleDuration)
        XCTAssertLessThan(test.inboxFocusDelay, production.inboxFocusDelay)
        XCTAssertLessThan(test.inboxHighlightVisibleDuration, production.inboxHighlightVisibleDuration)
        XCTAssertGreaterThan(test.noticeableWait, .zero)
        XCTAssertGreaterThan(test.confirmationSettleDelay, .zero)
        XCTAssertGreaterThan(test.receiptRevealDelay, .zero)
        XCTAssertGreaterThan(test.receiptVisibleDuration, test.receiptRevealDelay)
        XCTAssertGreaterThan(test.inboxFocusDelay, .zero)
        XCTAssertGreaterThan(test.inboxHighlightVisibleDuration, test.inboxFocusDelay)
    }

    func testFarmScopedPresentationRejectsAChangedFarm() {
        let initiatingFarmID = UUID()

        XCTAssertTrue(FarmScopedPresentationPolicy.mayPresent(
            initiatingFarmID: initiatingFarmID,
            activeFarmID: initiatingFarmID
        ))
        XCTAssertFalse(FarmScopedPresentationPolicy.mayPresent(
            initiatingFarmID: initiatingFarmID,
            activeFarmID: UUID()
        ))
        XCTAssertFalse(FarmScopedPresentationPolicy.mayPresent(
            initiatingFarmID: initiatingFarmID,
            activeFarmID: nil
        ))
    }

    func testConfirmationFailureNeverEmitsSuccessFeedback() {
        struct SaveFailure: LocalizedError {
            var errorDescription: String? { "Could not save" }
        }

        let failure = ConfirmationFailurePresentation.make(error: SaveFailure())

        XCTAssertEqual(failure.message, "Could not save")
        XCTAssertFalse(failure.emitsSuccessFeedback)
    }

    func testConfirmationFeedbackPostsExactlyOnceForANewConfirmation() {
        let event = ConfirmationCascadeEvent(
            activityID: UUID(),
            draftID: UUID(),
            farmID: UUID(),
            farmName: "Test farm",
            cropID: UUID(),
            cropName: "Oil palm",
            cropType: .sawit,
            activityType: .sell,
            amount: 1_000,
            month: Date(timeIntervalSince1970: 1_700_000_000),
            origin: .capture
        )
        var receivedEvents: [ConfirmationCascadeEvent] = []
        let token = NotificationCenter.default.addObserver(
            forName: .sekebunActivityConfirmed,
            object: nil,
            queue: nil
        ) { notification in
            if let received = ConfirmationCascadeCenter.event(from: notification) {
                receivedEvents.append(received)
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        XCTAssertTrue(ConfirmationCascadeCenter.postIfNew(event, wasAlreadyConfirmed: false))
        XCTAssertFalse(ConfirmationCascadeCenter.postIfNew(event, wasAlreadyConfirmed: true))
        XCTAssertEqual(receivedEvents, [event])
    }

}
