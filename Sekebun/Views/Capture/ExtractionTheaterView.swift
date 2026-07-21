import SwiftUI
import UIKit

enum ExtractionTheaterStage: Int, CaseIterable {
    case scanning
    case quantity
    case price
    case crop
    case assembling

    var step: Int { rawValue + 1 }
}

struct ExtractionTheaterSource {
    struct Recognition: Equatable {
        let sourceText: String
        let chipText: String
    }

    let text: String
    let imageData: Data?
    let quantity: Recognition?
    let price: Recognition?
    let crop: Recognition?

    var isImageOnly: Bool { text.isEmpty && imageData != nil }

    init(text: String, imageData: Data?, cropName: String?, cropSourceText: String?) {
        self.text = text
        self.imageData = imageData
        let visibleQuantity = Self.quantityRecognition(in: text)
        quantity = visibleQuantity
        price = Self.priceRecognition(in: text, quantity: visibleQuantity)
        if let cropName {
            crop = Recognition(sourceText: cropSourceText ?? "", chipText: cropName)
        } else {
            crop = nil
        }
    }

    private static func quantityRecognition(in text: String) -> Recognition? {
        firstMatch(
            in: text,
            pattern: #"(?i)\b\d+(?:[.,]\d+)*\s*(?:kg|kilogram|ton|tonne|t|sak|sacks?)\b"#
        ).map { Recognition(sourceText: $0, chipText: "Quantity \($0)") }
    }

    private static func priceRecognition(in text: String, quantity: Recognition?) -> Recognition? {
        firstMatch(
            in: text,
            pattern: #"(?i)Rp\s*\d+(?:[.,]\d+)*(?:\s*/\s*(?:kg|kilogram|ton|t|sak|sacks?))?"#
        ).map { match in
            var chipText = match
                .replacingOccurrences(of: #"(?i)^Rp\s*"#, with: "Rp ", options: .regularExpression)
                .replacingOccurrences(of: #"\s*/\s*"#, with: "/", options: .regularExpression)
            // In field shorthand, “1,850 kg @ Rp 2.350” explicitly relates the
            // visible price to the visible quantity unit. Normalize that relation
            // for the chip without inventing a value that is absent from evidence.
            if !chipText.contains("/"), text.contains("@"),
               let unit = quantity.flatMap({ quantityUnit(in: $0.sourceText) }) {
                chipText += "/\(unit)"
            }
            return Recognition(
                sourceText: match,
                chipText: chipText
            )
        }
    }

    private static func quantityUnit(in match: String) -> String? {
        guard let unit = firstMatch(in: match, pattern: #"(?i)(?:kg|kilogram|ton|tonne|t|sak|sacks?)\b"#) else {
            return nil
        }
        switch unit.lowercased() {
        case "kilogram": return "kg"
        case "tonne": return "ton"
        case "sack", "sacks": return "sack"
        default: return unit.lowercased()
        }
    }

    private static func firstMatch(in text: String, pattern: String) -> String? {
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(
                in: text,
                range: NSRange(text.startIndex..., in: text)
              ),
              let range = Range(match.range, in: text) else { return nil }
        return String(text[range])
    }
}

struct ExtractionTheaterView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let source: ExtractionTheaterSource
    let stage: ExtractionTheaterStage

    var body: some View {
        ZStack {
            Color.black.opacity(reduceTransparency ? 0.42 : 0.28)
                .ignoresSafeArea()

            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        theaterHeader

                        ProgressView(value: Double(stage.step), total: 5)
                            .tint(.green)
                            .accessibilityLabel("Analysis progress")
                            .accessibilityValue("Step \(stage.step) of 5")

                        evidencePanel
                        recognizedFields
                        assemblyPreview
                    }
                    .padding(18)
                    .frame(maxWidth: 380)
                    .background {
                        if reduceTransparency {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                        } else {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(.regularMaterial)
                        }
                    }
                    .shadow(color: .black.opacity(0.20), radius: 24, y: 12)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .center)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Reading evidence. \(stageDescription). Step \(stage.step) of 5.")
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("extraction-theater")
    }

    private var theaterHeader: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(reduceTransparency ? 0.16 : 0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: stage == .assembling ? "checkmark" : "viewfinder")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.green)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Reading evidence")
                    .font(.headline)
                Text(stageDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("extraction-stage")
                    .id(stage)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            Text("\(stage.step)/5")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private var evidencePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(source.imageData == nil ? "Source text" : "Original evidence", systemImage: source.imageData == nil ? "text.quote" : "photo")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("UNCHANGED")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if let data = source.imageData, let image = UIImage(data: data) {
                ScanImageView(image: image, isActive: stage == .scanning || stage == .assembling)
                    .frame(height: source.text.isEmpty ? 160 : 92)
            }

            if !source.text.isEmpty {
                Text(highlightedEvidence)
                    .font(.callout)
                    .lineSpacing(2)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("Source text. \(source.text)")
            } else {
                Text("Scanning the image for visible field details. Nothing is filled until the evidence supports it.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var recognizedFields: some View {
        let recognitions = visibleRecognitions
        if recognitions.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.green)
                Text(source.isImageOnly ? "Looking for source-backed fields" : "Finding visible values")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 36)
            .transition(.opacity)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    recognitionChips(recognitions)
                }
                VStack(alignment: .leading, spacing: 8) {
                    recognitionChips(recognitions)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func recognitionChips(_ recognitions: [ExtractionTheaterSource.Recognition]) -> some View {
        ForEach(Array(recognitions.enumerated()), id: \.offset) { _, recognition in
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                Text(recognition.chipText)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.green)
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
            .background(Color.green.opacity(reduceTransparency ? 0.15 : 0.10), in: Capsule())
            .transition(chipTransition)
            .accessibilityLabel("Recognized \(recognition.chipText)")
        }
    }

    @ViewBuilder
    private var assemblyPreview: some View {
        if stage == .assembling {
            HStack(spacing: 10) {
                Image(systemName: "doc.badge.gearshape")
                    .font(.title3)
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Building your review")
                        .font(.subheadline.weight(.semibold))
                    Text("You decide what gets saved")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var visibleRecognitions: [ExtractionTheaterSource.Recognition] {
        var items: [ExtractionTheaterSource.Recognition] = []
        if stage.rawValue >= ExtractionTheaterStage.quantity.rawValue, let quantity = source.quantity {
            items.append(quantity)
        }
        if stage.rawValue >= ExtractionTheaterStage.price.rawValue, let price = source.price {
            items.append(price)
        }
        if stage.rawValue >= ExtractionTheaterStage.crop.rawValue, let crop = source.crop {
            items.append(.init(sourceText: crop.sourceText, chipText: "Crop \(crop.chipText)"))
        }
        return items
    }

    private var activeRecognition: ExtractionTheaterSource.Recognition? {
        switch stage {
        case .quantity: source.quantity
        case .price: source.price
        case .crop: source.crop
        case .scanning, .assembling: nil
        }
    }

    private var highlightedEvidence: AttributedString {
        var value = AttributedString(source.text)
        guard let token = activeRecognition?.sourceText, !token.isEmpty,
              let range = value.range(of: token, options: [.caseInsensitive]) else { return value }
        value[range].foregroundColor = .primary
        value[range].backgroundColor = Color.green.opacity(reduceTransparency ? 0.28 : 0.20)
        value[range].font = .callout.bold()
        return value
    }

    private var stageDescription: String {
        switch stage {
        case .scanning:
            source.isImageOnly ? "Scanning image" : "Finding visible details"
        case .quantity:
            source.quantity == nil ? "Checking quantities" : "Quantity found"
        case .price:
            source.price == nil ? "Checking values" : "Price found"
        case .crop:
            source.crop == nil ? "Matching farm context" : "Crop matched"
        case .assembling:
            "Preparing a reviewable proposal"
        }
    }

    private var chipTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .scale(scale: 0.25).combined(with: .move(edge: .top)).combined(with: .opacity)
    }
}

private struct ScanImageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let image: UIImage
    let isActive: Bool

    @State private var scanAtBottom = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()

                if isActive {
                    LinearGradient(
                        colors: [.clear, .green.opacity(0.12), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: reduceMotion ? 2 : 24)
                    .offset(y: reduceMotion ? proxy.size.height / 2 : (scanAtBottom ? max(0, proxy.size.height - 24) : 0))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.10), lineWidth: 1)
        }
        .task(id: isActive) {
            guard isActive, !reduceMotion else { return }
            scanAtBottom = false
            while !Task.isCancelled {
                withAnimation(.linear(duration: 1.15)) { scanAtBottom = true }
                try? await Task.sleep(for: .seconds(1.15))
                scanAtBottom = false
            }
        }
        .accessibilityHidden(true)
    }
}

private struct WaitingSheen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isActive: Bool
    @State private var leading = true

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [.green.opacity(0.10), .green, .green.opacity(0.10)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: reduceMotion ? proxy.size.width : proxy.size.width * 0.45)
                .offset(x: reduceMotion ? 0 : (leading ? -proxy.size.width * 0.2 : proxy.size.width * 0.75))
        }
        .task(id: isActive) {
            guard isActive, !reduceMotion else { return }
            while !Task.isCancelled {
                withAnimation(.easeInOut(duration: 1.05)) { leading.toggle() }
                try? await Task.sleep(for: .seconds(1.05))
            }
        }
        .accessibilityHidden(true)
    }
}
