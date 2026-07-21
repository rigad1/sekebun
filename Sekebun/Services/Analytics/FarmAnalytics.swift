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

    static func revenueValue(for activity: Activity) -> Int {
        guard activity.activityType == .sell else { return 0 }
        return monetaryValue(for: activity)
    }

    static func costValue(for activity: Activity) -> Int {
        switch activity.activityType {
        case .buyInput, .fertilize, .spray, .trim:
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
