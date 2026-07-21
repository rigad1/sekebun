import SwiftData
import SwiftUI

/// User-selected context carried into capture. This is presentation context rather
/// than inferred evidence: the review screen remains the final authority.
struct CapturePrefill: Identifiable {
    let id = UUID()
    let cropID: UUID
    let cropName: String
    let activityType: ActivityType
    let suggestedText: String
}

/// Root integration: present this from the global + button. It transitions from
/// capture to review without requiring Shell to understand extraction state.
struct CaptureReviewFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: ExtractionDraft?

    let prefill: CapturePrefill?
    let startWithSample: Bool

    init(prefill: CapturePrefill? = nil, startWithSample: Bool = false) {
        self.prefill = prefill
        self.startWithSample = startWithSample
    }

    var body: some View {
        ZStack {
            if let draft {
                NavigationStack {
                    ReviewProposalView(draft: draft, onConfirmed: { _ in dismiss() })
                }
                .transition(reviewTransition)
            } else {
                CaptureFlowView(prefill: prefill, startWithSample: startWithSample, onDraftReady: { self.draft = $0 })
                    .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.14) : .snappy(duration: 0.32, extraBounce: 0),
            value: draft?.id
        )
    }

    private var reviewTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .scale(scale: 0.98).combined(with: .opacity)
    }
}
