import Foundation

/// One complete calendar-month bucket for the portfolio cashflow chart.
struct MonthlyCashflowPoint: Identifiable, Equatable, Sendable {
    var id: Date { month }
    let month: Date
    let revenue: Int
    let costs: Int
    var net: Int { revenue - costs }
}

/// Per-crop calendar-month values used by the yield and money charts.
struct CropMonthlyPoint: Identifiable, Equatable, Sendable {
    var id: Date { month }
    let month: Date
    let harvestedKilograms: Double
    let revenue: Int
    let costs: Int
    var net: Int { revenue - costs }
}

struct CropPerformanceSummary: Equatable, Sendable {
    let harvestedKilograms: Double
    let revenue: Int
    let costs: Int
    var net: Int { revenue - costs }
}

/// One inspectable month of confirmed activity for a single active farm.
/// This is a projection, never a persisted report snapshot.
struct MonthlyFarmReview: Equatable, Sendable {
    let month: Date
    let generatedAt: Date
    let revenue: Int
    let costs: Int
    let harvestedKilograms: Double
    let confirmedRecordCount: Int
    let evidenceSourceCount: Int
    let unpaidReceivables: Int
    let activityCounts: [MonthlyActivityCount]
    let crops: [MonthlyCropReview]

    var net: Int { revenue - costs }
}

struct MonthlyActivityCount: Identifiable, Equatable, Sendable {
    var id: ActivityType { activityType }
    let activityType: ActivityType
    let count: Int
}

struct MonthlyCropReview: Identifiable, Equatable, Sendable {
    let cropID: UUID
    let cropName: String
    let cropType: CropType
    let harvestedKilograms: Double
    let revenue: Int
    let costs: Int
    let confirmedRecordCount: Int

    var id: UUID { cropID }
    var net: Int { revenue - costs }
}

/// Inspectable, side-effect-free aggregation of confirmed activities.
///
/// Revenue is a confirmed sale value. Costs are confirmed input, fertilizer,
/// spray, or trimming values. Transfers, observations, and harvest records are
/// intentionally excluded from money totals to avoid double counting.
@MainActor
enum FarmAnalytics {
    static func monthlyCashflow(
        activities: [Activity],
        through endDate: Date,
        monthCount: Int = 12,
        calendar: Calendar = localCalendar
    ) -> [MonthlyCashflowPoint] {
        monthStarts(through: endDate, count: monthCount, calendar: calendar).map { month in
            let monthActivities = activities.filter {
                calendar.isDate($0.date, equalTo: month, toGranularity: .month)
            }
            return MonthlyCashflowPoint(
                month: month,
                revenue: monthActivities.reduce(0) { $0 + revenueValue(for: $1) },
                costs: monthActivities.reduce(0) { $0 + costValue(for: $1) }
            )
        }
    }

    static func monthlyPerformance(
        for cropID: UUID,
        activities: [Activity],
        through endDate: Date,
        monthCount: Int = 12,
        calendar: Calendar = localCalendar
    ) -> [CropMonthlyPoint] {
        let cropActivities = activities.filter { $0.cropID == cropID }
        return monthStarts(through: endDate, count: monthCount, calendar: calendar).map { month in
            let matches = cropActivities.filter {
                calendar.isDate($0.date, equalTo: month, toGranularity: .month)
            }
            return CropMonthlyPoint(
                month: month,
                harvestedKilograms: matches.reduce(0) { $0 + harvestedKilograms(for: $1) },
                revenue: matches.reduce(0) { $0 + revenueValue(for: $1) },
                costs: matches.reduce(0) { $0 + costValue(for: $1) }
            )
        }
    }

    static func performance(
        for cropID: UUID,
        activities: [Activity],
        from startDate: Date? = nil,
        through endDate: Date? = nil
    ) -> CropPerformanceSummary {
        let matches = activities.filter { activity in
            guard activity.cropID == cropID else { return false }
            if let startDate, activity.date < startDate { return false }
            if let endDate, activity.date > endDate { return false }
            return true
        }
        return CropPerformanceSummary(
            harvestedKilograms: matches.reduce(0) { $0 + harvestedKilograms(for: $1) },
            revenue: matches.reduce(0) { $0 + revenueValue(for: $1) },
            costs: matches.reduce(0) { $0 + costValue(for: $1) }
        )
    }

    static func monthlyReview(
        farmID: UUID,
        activities: [Activity],
        crops: [Crop],
        month: Date,
        generatedAt: Date,
        calendar: Calendar = localCalendar
    ) -> MonthlyFarmReview {
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
        let periodEnd = min(generatedAt, monthEnd.addingTimeInterval(-1))
        let supportedCrops = crops.filter { $0.type.isSupportedInBeta }
        let supportedCropIDs = Set(supportedCrops.map(\.id))
        let scopedActivities = activities.filter { $0.farmID == farmID }
        let monthActivities = scopedActivities.filter { activity in
            activity.date >= monthStart && activity.date <= periodEnd &&
                (activity.cropID == nil || supportedCropIDs.contains(activity.cropID!))
        }

        let activityCounts = ActivityType.allCases.compactMap { type -> MonthlyActivityCount? in
            let count = monthActivities.filter { $0.activityType == type }.count
            return count == 0 ? nil : MonthlyActivityCount(activityType: type, count: count)
        }
        let cropReviews = supportedCrops
            .sorted { $0.type.presentationOrder < $1.type.presentationOrder }
            .map { crop in
                let cropActivities = monthActivities.filter { $0.cropID == crop.id }
                return MonthlyCropReview(
                    cropID: crop.id,
                    cropName: crop.name,
                    cropType: crop.type,
                    harvestedKilograms: cropActivities.reduce(0) { $0 + harvestedKilograms(for: $1) },
                    revenue: cropActivities.reduce(0) { $0 + revenueValue(for: $1) },
                    costs: cropActivities.reduce(0) { $0 + costValue(for: $1) },
                    confirmedRecordCount: cropActivities.count
                )
            }

        let unpaidReceivables = RulesEngine.outstandingReceivableActivities(
            activities: scopedActivities,
            crops: supportedCrops,
            asOf: periodEnd
        ).reduce(0) { $0 + (FarmAnalytics.revenueValue(for: $1)) }

        return MonthlyFarmReview(
            month: monthStart,
            generatedAt: generatedAt,
            revenue: monthActivities.reduce(0) { $0 + revenueValue(for: $1) },
            costs: monthActivities.reduce(0) { $0 + costValue(for: $1) },
            harvestedKilograms: monthActivities.reduce(0) { $0 + harvestedKilograms(for: $1) },
            confirmedRecordCount: monthActivities.count,
            evidenceSourceCount: Set(monthActivities.map(\.evidenceID)).count,
            unpaidReceivables: unpaidReceivables,
            activityCounts: activityCounts,
            crops: cropReviews
        )
    }

    static func revenueValue(for activity: Activity) -> Int {
        guard activity.activityType == .sell else { return 0 }
        return monetaryValue(for: activity)
    }

    static func costValue(for activity: Activity) -> Int {
        switch activity.activityType {
        // Land work is spend the same way an input purchase is: the clearing crew
        // is paid, so the money belongs in costs, not in a separate ledger.
        case .buyInput, .fertilize, .spray, .trim, .clearLand, .plant:
            monetaryValue(for: activity)
        case .sell, .harvest, .transferMoney, .observation:
            0
        }
    }

    static func harvestedKilograms(for activity: Activity) -> Double {
        guard activity.activityType == .harvest, let quantity = activity.quantity else { return 0 }
        switch activity.unit?.lowercased() {
        case "kg", "kilogram", "kilograms":
            return quantity
        case "t", "ton", "tonne", "tonnes":
            return quantity * 1_000
        default:
            return 0
        }
    }

    nonisolated static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar
    }

    private static func monetaryValue(for activity: Activity) -> Int {
        if let totalValue = activity.totalValue { return totalValue }
        guard let quantity = activity.quantity, let price = activity.pricePerUnit else { return 0 }
        return Int((quantity * Double(price)).rounded())
    }

    private static func monthStarts(
        through endDate: Date,
        count: Int,
        calendar: Calendar
    ) -> [Date] {
        guard count > 0 else { return [] }
        let endMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: endDate))!
        return (0..<count).reversed().compactMap {
            calendar.date(byAdding: .month, value: -$0, to: endMonth)
        }
    }
}
