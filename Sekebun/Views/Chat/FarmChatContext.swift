import Foundation

/// Flattens the farm's recent confirmed records into one compact plain-text block
/// used to ground chat answers. Retrieval = SwiftData query + this projection;
/// no data leaves the device except inside an explicit chat request.
@MainActor
enum FarmChatContext {
    static func build(
        farm: Farm?,
        crops: [Crop],
        activities: [Activity],
        asOf: Date,
        historyDays: Int = 60,
        maxActivityLines: Int = 80
    ) -> String {
        var lines: [String] = []
        let supportedCrops = crops.filter { $0.type.isSupportedInBeta }
        let supportedCropIDs = Set(supportedCrops.map(\.id))
        let supportedActivities = activities.filter { activity in
            guard let cropID = activity.cropID else { return true }
            return supportedCropIDs.contains(cropID)
        }

        if let farm {
            lines.append("FARM: \(farm.name) · \(farm.location)")
        }
        lines.append("TODAY: \(SekebunFormatters.fullDate.string(from: asOf))")

        lines.append("CROPS:")
        for crop in supportedCrops.sorted(by: { $0.type.presentationOrder < $1.type.presentationOrder }) {
            var parts = [
                "\(crop.type.displayName) · \(crop.displayBlockLabel) · stage \(crop.currentStage.displayName)"
            ]
            if let area = crop.areaHa { parts.append("\(area) ha") }
            if let trees = crop.treeCount { parts.append("\(trees) trees") }
            lines.append("- " + parts.joined(separator: " · "))
        }
        if supportedCrops.contains(where: { $0.type == .durian && $0.currentStage == .growing }) {
            lines.append("NOTE: Durian is 2 years old and pre-fruiting. It has no harvest revenue yet; recorded costs are expected orchard investment.")
        }

        let attention = RulesEngine.needsAttention(
            activities: supportedActivities,
            crops: supportedCrops,
            asOf: asOf
        )
        if !attention.isEmpty {
            lines.append("NEEDS ATTENTION NOW:")
            for item in attention {
                lines.append("- \(item.cropName): \(item.title). \(item.detail)")
            }
        }

        let cashflow = FarmAnalytics.monthlyCashflow(
            activities: supportedActivities,
            through: asOf,
            monthCount: 2
        )
        if !cashflow.isEmpty {
            lines.append("CASHFLOW:")
            for point in cashflow {
                let month = point.month.formatted(.dateTime.month(.wide))
                lines.append(
                    "- \(month): revenue \(SekebunFormatters.compactRupiah(point.revenue)), "
                        + "costs \(SekebunFormatters.compactRupiah(point.costs)), "
                        + "net \(SekebunFormatters.compactRupiah(point.net))"
                )
            }
        }

        let cutoff = FarmAnalytics.localCalendar.date(byAdding: .day, value: -historyDays, to: asOf) ?? asOf
        let recent = supportedActivities
            .filter { $0.date >= cutoff && $0.date <= asOf }
            .sorted { $0.date > $1.date }
            .prefix(maxActivityLines)
        lines.append("CONFIRMED RECORDS (last \(historyDays) days, newest first):")
        for activity in recent {
            lines.append("- " + line(for: activity))
        }

        let joined = lines.joined(separator: "\n")
        return joined.count > 9_000 ? String(joined.prefix(9_000)) : joined
    }

    private static func line(for activity: Activity) -> String {
        var parts: [String] = [
            SekebunFormatters.shortDate.string(from: activity.date),
            activity.crop?.type.displayName ?? "Farm",
            activity.activityType.displayName
        ]
        if let quantity = activity.quantity {
            let amount = quantity.formatted(.number.precision(.fractionLength(0...1)))
            parts.append("\(amount) \(activity.unit ?? "")".trimmingCharacters(in: .whitespaces))
        }
        if let price = activity.pricePerUnit {
            parts.append("@ Rp\(price.formatted(.number.grouping(.automatic)))")
        }
        if let total = activity.totalValue {
            parts.append("= \(SekebunFormatters.compactRupiah(total))")
        }
        if let sender = activity.evidence?.sender {
            parts.append("from \(sender)")
        }
        if let notes = activity.notes, !notes.isEmpty {
            parts.append("“\(notes.prefix(70))”")
        }
        return parts.joined(separator: " · ")
    }
}
