import SwiftData
import SwiftUI

/// The owner opens this to see which crop needs attention and where each sits in its year.
struct KebunView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var activities: [Activity]
    @Namespace private var cropNavigation

    private var orderedCrops: [Crop] {
        crops.sorted {
            if $0.type.presentationOrder != $1.type.presentationOrder {
                return $0.type.presentationOrder < $1.type.presentationOrder
            }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let farm = farms.first {
                    farmHeader(farm)

                    ForEach(orderedCrops) { crop in
                        NavigationLink {
                            CropDetailView(crop: crop)
                                .cropDetailTransition(id: crop.id, in: cropNavigation, reduceMotion: reduceMotion)
                        } label: {
                            LivingCropCard(crop: crop)
                                .cropCardTransition(id: crop.id, in: cropNavigation, reduceMotion: reduceMotion)
                        }
                        .buttonStyle(CropCardPressStyle())
                        .accessibilityHint("Opens \(crop.name) details")
                    }
                } else {
                    ContentUnavailableView(
                        "No crops yet",
                        systemImage: "square.stack.3d.up.slash",
                        description: Text("Add the first crop to begin seeing its season and field rhythm.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 420)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Farm")
        .navigationBarTitleDisplayMode(.large)
    }

    private func farmHeader(_ farm: Farm) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(farm.name)
                .font(.headline)
            if let location = displayLocation(for: farm) {
                Text(location)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
    }

    /// Avoid repeating a locality already present in the farm's user-authored name.
    private func displayLocation(for farm: Farm) -> String? {
        let components = farm.location
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !farm.name.localizedCaseInsensitiveContains($0) }
        let location = components.joined(separator: ", ")
        return location.isEmpty ? nil : location
    }
}

private struct LivingCropCard: View {
    let crop: Crop

    private var hero: CropHeroStat { CropHeroStat(crop: crop) }
    private var latestEvidence: Date? { crop.activities.map(\.date).max() }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 11) {
                Image(systemName: crop.type.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(crop.type.accentColor)
                    .frame(width: 38, height: 38)
                    .background(crop.type.accentColor.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(crop.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(crop.displayBlockLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Text(crop.currentStage.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(crop.type.accentColor.opacity(0.14), in: Capsule())
            }

            SeasonBandView(cropType: crop.type, size: .mini)

            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hero.value)
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(hero.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(SekebunFormatters.freshness(from: latestEvidence))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider().overlay(.primary.opacity(0.08))

            HStack(spacing: 9) {
                Image(systemName: "arrow.forward.circle.fill")
                    .foregroundStyle(crop.type.accentColor)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Next")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(crop.type.nextAction)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(18)
        .background {
            LinearGradient(
                colors: [crop.type.accentColor.opacity(0.15), Color(uiColor: .secondarySystemBackground).opacity(0.94)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(crop.name), \(crop.displayBlockLabel). \(crop.currentStage.displayName). \(hero.label): \(hero.value). Next: \(crop.type.nextAction). Evidence \(SekebunFormatters.freshness(from: latestEvidence)).")
    }
}

private struct CropHeroStat {
    let value: String
    let label: String

    init(crop: Crop) {
        let calendar = Calendar.current
        let referenceYear = crop.activities.map { calendar.component(.year, from: $0.date) }.max() ?? calendar.component(.year, from: .now)
        let ytd = crop.activities.filter { calendar.component(.year, from: $0.date) == referenceYear }
        let revenue = ytd.filter { $0.activityType == .sell }.compactMap(\.totalValue).reduce(0, +)
        let yield = ytd.filter { $0.activityType == .harvest }.compactMap(\.quantity).reduce(0, +)
        if revenue > 0 {
            value = SekebunFormatters.rupiah(revenue)
            label = "revenue · \(referenceYear) YTD"
        } else {
            value = "\(yield.formatted(.number.precision(.fractionLength(0)))) kg"
            label = "harvested · \(referenceYear) YTD"
        }
    }
}

private struct CropCardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0), value: configuration.isPressed)
    }
}

private extension View {
    @ViewBuilder
    func cropCardTransition(id: UUID, in namespace: Namespace.ID, reduceMotion: Bool) -> some View {
        if reduceMotion { self } else { self.matchedTransitionSource(id: id, in: namespace) }
    }

    @ViewBuilder
    func cropDetailTransition(id: UUID, in namespace: Namespace.ID, reduceMotion: Bool) -> some View {
        if reduceMotion { self } else { self.navigationTransition(.zoom(sourceID: id, in: namespace)) }
    }
}
