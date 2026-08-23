import SwiftUI

enum SekebunMotionRole: CaseIterable, Sendable {
    case feedback
    case disclosure
    case continuity
    case success
    case activeWork
}

enum SekebunMotionPresentation: Equatable, Sendable {
    case tintAndScale
    case targetedTransition
    case spatialContinuity
    case highlight
    case indeterminateProgress
    case tint
    case dissolve
    case staticHighlight
    case staticStatus

    var isSpatialOrLooping: Bool {
        switch self {
        case .tintAndScale, .targetedTransition, .spatialContinuity, .indeterminateProgress:
            true
        case .highlight, .tint, .dissolve, .staticHighlight, .staticStatus:
            false
        }
    }
}

/// Presentation semantics for the trust-critical capture and confirmation flow.
/// Views still read `accessibilityReduceMotion` at their boundary and construct
/// this value; business and persistence services never depend on motion.
struct SekebunMotionPolicy: Sendable {
    let reduceMotion: Bool

    func presentation(for role: SekebunMotionRole) -> SekebunMotionPresentation {
        if reduceMotion {
            switch role {
            case .feedback: .tint
            case .disclosure: .dissolve
            case .continuity, .success: .staticHighlight
            case .activeWork: .staticStatus
            }
        } else {
            switch role {
            case .feedback: .tintAndScale
            case .disclosure: .targetedTransition
            case .continuity: .spatialContinuity
            case .success: .highlight
            case .activeWork: .indeterminateProgress
            }
        }
    }

    func duration(for role: SekebunMotionRole) -> TimeInterval {
        switch role {
        case .feedback: 0.15
        case .disclosure: 0.21
        case .continuity: 0.32
        case .success: 0.18
        case .activeWork: 0
        }
    }

    func animation(for role: SekebunMotionRole) -> Animation? {
        guard role != .activeWork else { return nil }
        return .easeOut(duration: duration(for: role))
    }
}

struct SekebunPresentationTiming: Equatable, Sendable {
    let noticeableWait: Duration
    let confirmationSettleDelay: Duration
    let receiptRevealDelay: Duration
    let receiptVisibleDuration: Duration
    let inboxFocusDelay: Duration
    let inboxHighlightVisibleDuration: Duration

    static let production = SekebunPresentationTiming(
        noticeableWait: .milliseconds(250),
        confirmationSettleDelay: .milliseconds(180),
        receiptRevealDelay: .milliseconds(320),
        receiptVisibleDuration: .seconds(4),
        inboxFocusDelay: .milliseconds(220),
        inboxHighlightVisibleDuration: .seconds(1.2)
    )

    /// Shortens presentation-only waits while retaining their causal order.
    /// The override is selected only by the existing UI-test launch argument.
    static let uiTesting = SekebunPresentationTiming(
        noticeableWait: .milliseconds(10),
        confirmationSettleDelay: .milliseconds(20),
        receiptRevealDelay: .milliseconds(80),
        receiptVisibleDuration: .seconds(3.5),
        inboxFocusDelay: .milliseconds(10),
        inboxHighlightVisibleDuration: .milliseconds(120)
    )

    static func forLaunch(arguments: [String]) -> SekebunPresentationTiming {
        arguments.contains("--ui-testing") ? .uiTesting : .production
    }
}

enum FarmScopedPresentationPolicy {
    static func mayPresent(initiatingFarmID: UUID, activeFarmID: UUID?) -> Bool {
        initiatingFarmID == activeFarmID
    }
}

private struct SekebunPresentationTimingKey: EnvironmentKey {
    static let defaultValue = SekebunPresentationTiming.production
}

extension EnvironmentValues {
    var sekebunPresentationTiming: SekebunPresentationTiming {
        get { self[SekebunPresentationTimingKey.self] }
        set { self[SekebunPresentationTimingKey.self] = newValue }
    }
}
