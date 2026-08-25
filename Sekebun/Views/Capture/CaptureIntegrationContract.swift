import SwiftData
import SwiftUI

/// User-selected context carried into capture. This is presentation context rather
/// than inferred evidence: the review screen remains the final authority.
struct CapturePrefill: Identifiable, Hashable, Sendable {
    let id = UUID()
    let cropID: UUID
    let cropName: String
    let activityType: ActivityType
    let suggestedText: String
}

/// A Record-menu intent that must not silently pick a crop.
enum CaptureIntent: Hashable, Sendable {
    case harvest
    case expense
    case photo

    var activityType: ActivityType? {
        switch self {
        case .harvest: .harvest
        case .expense: .buyInput
        case .photo: nil
        }
    }
}

/// Root integration: present this from the global + button. It transitions from
/// capture to review without requiring Shell to understand extraction state.
struct CaptureReviewFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: ExtractionDraft?

    let activeFarmID: UUID?
    let prefill: CapturePrefill?
    let hintActivityType: ActivityType?
    let startWithSample: Bool
    let extractor: CaptureExtractionCoordinator.Extractor

    init(
        activeFarmID: UUID? = nil,
        prefill: CapturePrefill? = nil,
        hintActivityType: ActivityType? = nil,
        startWithSample: Bool = false,
        extractor: @escaping CaptureExtractionCoordinator.Extractor = { input, destination in
            await ExtractionService.shared.extract(input, destination: destination)
        }
    ) {
        self.activeFarmID = activeFarmID
        self.prefill = prefill
        self.hintActivityType = hintActivityType
        self.startWithSample = startWithSample
        self.extractor = extractor
    }

    var body: some View {
        ZStack {
            if let draft {
                NavigationStack {
                    ReviewProposalView(activeFarmID: activeFarmID, draft: draft, onConfirmed: { _ in dismiss() })
                }
                .transition(.opacity)
            } else {
                CaptureFlowView(
                    activeFarmID: activeFarmID,
                    prefill: prefill,
                    hintActivityType: hintActivityType,
                    startWithSample: startWithSample,
                    extractor: extractor,
                    onDraftReady: { self.draft = $0 }
                )
                    .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.14) : .snappy(duration: 0.32, extraBounce: 0),
            value: draft?.id
        )
    }

}
