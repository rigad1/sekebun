import SwiftUI

struct CP0DashboardPreviewView: View {
    private let primaryAttention = CP0PreviewFixtures.attention.first { $0.isPrimary }
    private let remainingAttention = CP0PreviewFixtures.attention.filter { !$0.isPrimary }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    titleBlock
                    attentionSection
                    kebunSection
                    monthSection
                    recentSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color(uiColor: .systemBackground))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {}) {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Capture farm update")
                }
            }
        }
        .tint(.primary)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Today")
                .font(.largeTitle.bold())
            Text(CP0PreviewFixtures.asOfLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(CP0PreviewFixtures.farmName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    private var attentionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Needs attention", count: CP0PreviewFixtures.attention.count)

            if let primaryAttention {
                PrimaryAttentionRow(item: primaryAttention)
            }

            VStack(spacing: 0) {
                ForEach(Array(remainingAttention.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider() }
                    CompactAttentionRow(item: item)
                }
            }
        }
    }

    private var kebunSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "Kebun")
            VStack(spacing: 0) {
                ForEach(Array(CP0PreviewFixtures.cropOperations.enumerated()), id: \.element.id) { index, crop in
                    if index > 0 { Divider() }
                    CropOperationRow(crop: crop)
                }
            }
        }
    }

    private var monthSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "This month")
            HStack(spacing: 0) {
                MetricColumn(label: "Sales", value: "Rp 21.78M", detail: "3 confirmed")
                Divider().frame(height: 52)
                MetricColumn(label: "Inputs", value: "Rp 1.89M", detail: "2 purchases")
                Divider().frame(height: 52)
                MetricColumn(label: "Net", value: "Rp 19.89M", detail: "1–18 Jul")
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionHeading(title: "Recent evidence")
            ForEach(CP0PreviewFixtures.recentEvidence) { evidence in
                HStack(spacing: 10) {
                    Image(systemName: evidence.symbol)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(evidence.title).font(.subheadline.weight(.medium))
                        Text(evidence.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Text(evidence.time).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
            }
        }
    }
}

private struct SectionHeading: View {
    let title: String
    var count: Int? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.headline)
            Spacer()
            if let count {
                Text("\(count)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PrimaryAttentionRow: View {
    let item: PreviewAttention

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(.primary)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text(item.title).font(.headline)
                }
                Text(item.reason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 7) {
                    Text(item.owner).fontWeight(.semibold)
                    Text("·")
                    Text(item.due)
                    Spacer()
                    Text(item.evidence)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

private struct CompactAttentionRow: View {
    let item: PreviewAttention

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "circle.inset.filled")
                .font(.caption2)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.subheadline.weight(.semibold))
                Text(item.reason).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(item.due).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

private struct CropOperationRow: View {
    let crop: PreviewCropOperation

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(crop.name).font(.subheadline.weight(.semibold))
                Text("Blok \(crop.block) · \(crop.state)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 132, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                Text(crop.nextAction).font(.caption.weight(.medium)).lineLimit(1)
                Text("Evidence \(crop.freshness) ago")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

private struct MetricColumn: View {
    let label: String
    let value: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.subheadline.monospacedDigit().weight(.semibold))
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }
}

#Preview("Dashboard · Light") {
    CP0DashboardPreviewView().preferredColorScheme(.light)
}

#Preview("Dashboard · Dark") {
    CP0DashboardPreviewView().preferredColorScheme(.dark)
}
