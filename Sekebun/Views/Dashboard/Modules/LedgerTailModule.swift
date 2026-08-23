import SwiftUI
import UIKit

/// The records the rest of the screen was computed from.
///
/// Always last, on every dashboard. A number anywhere above here can be followed
/// down to a row in this list, and from that row to the original evidence — which is
/// the whole reason a compiled dashboard is allowed to exist at all.
struct LedgerTailModule: View {
    let context: CropDashboardContext
    let reduceMotion: Bool
    let onSelect: (Activity) -> Void

    private var activities: [Activity] { context.recentActivities }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            SekebunSectionLabel("Records")
            if activities.isEmpty {
                ContentUnavailableView(
                    "No field updates yet",
                    systemImage: "tray",
                    description: Text("Capture the first field update for \(context.crop.name).")
                )
            } else {
                ForEach(activities) { activity in
                    Button {
                        onSelect(activity)
                    } label: {
                        ActivityDetailRow(activity: activity, tint: context.tint, asOf: context.asOf)
                    }
                    .buttonStyle(CropEvidencePressStyle(reduceMotion: reduceMotion))
                    .accessibilityHint("Opens the confirmed activity record and source evidence")
                }
            }
        }
    }
}

struct CropEvidencePressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0), value: configuration.isPressed)
    }
}

struct ActivityDetailRow: View {
    let activity: Activity
    let tint: Color
    var asOf: Date = DemoClock.asOf

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: activity.activityType.symbolName)
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(activity.activityType.displayName).font(SekebunTypography.rowTitle)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(SekebunFormatters.day(activity.date, relativeTo: asOf))
                            .font(SekebunTypography.data)
                            .foregroundStyle(.secondary)
                        Label("Confirmed", systemImage: "checkmark")
                            .font(SekebunTypography.provenance.weight(.semibold))
                            .foregroundStyle(tint)
                    }
                }
                if let quantity = activity.quantity, let unit = activity.unit {
                    Text("\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(unit)")
                        .font(SekebunTypography.data)
                }
                if let value = activity.totalValue {
                    Text(SekebunFormatters.moneyExact(value))
                        .font(SekebunTypography.data.weight(.semibold))
                }
                if let notes = activity.notes {
                    Text(notes)
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 7)
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .accessibilityElement(children: .combine)
    }
}

/// One confirmed record, with the evidence it came from one scroll below it.
struct ActivityRecordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let activity: Activity
    let tint: Color

    var body: some View {
        NavigationStack {
            List {
                Section("Activity") {
                    LabeledContent("Type", value: activity.activityType.displayName)
                    LabeledContent("Date", value: SekebunFormatters.fullDate.string(from: activity.date))
                    if let quantity = activity.quantity, let unit = activity.unit {
                        LabeledContent(
                            "Quantity",
                            value: "\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(unit)"
                        )
                        .monospacedDigit()
                    }
                    if let amount = activity.totalValue {
                        LabeledContent("Value", value: SekebunFormatters.moneyExact(amount))
                            .monospacedDigit()
                    }
                    if let block = activity.block {
                        LabeledContent("Block", value: block.displayLabel)
                    }
                }

                Section("Verification") {
                    HStack {
                        Text("Outcome")
                        Spacer()
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Confirmed")
                        }
                        .foregroundStyle(tint)
                    }
                    .accessibilityElement(children: .combine)
                    LabeledContent("Confidence", value: activity.confidence.rawValue.capitalized)
                    LabeledContent(
                        "Source",
                        value: activity.evidence?.channel == .shareExtension ? "Share extension" : "Sekebun"
                    )
                }

                if let evidence = activity.evidence {
                    Section("Source evidence") {
                        if let rawText = evidence.rawText, !rawText.isEmpty {
                            Text(rawText)
                                .font(SekebunTypography.body)
                                .textSelection(.enabled)
                        }
                        if let imageData = evidence.imageData, let image = UIImage(data: imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(
                                    RoundedRectangle(
                                        cornerRadius: SekebunVisualLanguage.elementCorner,
                                        style: .continuous
                                    )
                                )
                                .overlay {
                                    RoundedRectangle(
                                        cornerRadius: SekebunVisualLanguage.elementCorner,
                                        style: .continuous
                                    )
                                    .stroke(.primary.opacity(0.10), lineWidth: 1)
                                }
                                .accessibilityLabel("Original source image")
                        }
                    }
                }
            }
            .navigationTitle("Activity record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
