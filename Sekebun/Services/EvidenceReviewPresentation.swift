import Foundation

/// Shared, deterministic copy for the Inbox and Review hierarchy.
///
/// These functions deliberately accept plain values instead of SwiftData
/// models so the metric and title contract can be tested without rendering a
/// view or depending on fetch order.
enum EvidenceReviewPresentation {
    static func inboxTitle(
        for activityType: ActivityType?,
        cropName: String,
        evidenceKind: EvidenceKind?,
        failureMessage: String?
    ) -> String {
        let context = normalizedContext(cropName)
        guard let activityType else {
            return failureMessage == nil ? "Field update" : "Manual review needed"
        }

        switch activityType {
        case .sell:
            return context + " sale"
        case .harvest:
            return context + " harvest report"
        case .fertilize:
            return context + " fertilizing"
        case .spray:
            return context + " treatment"
        case .trim:
            return context + " maintenance"
        case .buyInput:
            return evidenceKind == .receipt ? context + " input receipt" : context + " input purchase"
        case .transferMoney:
            return context + " payment transfer"
        case .observation:
            return context + " observation"
        case .clearLand:
            return context + " land clearing"
        case .plant:
            return context + " planting"
        }
    }

    static func paymentLabel(for state: PaymentState?) -> String {
        state?.displayName ?? "Payment not recorded"
    }

    /// Returns the complete sale line whenever quantity and price are known.
    /// The total is recalculated from those inputs, so a stale extracted total
    /// cannot make the equation disagree with its operands.
    static func saleEquation(
        quantity: Double?,
        unit: String?,
        pricePerUnit: Int?,
        totalValue: Int?,
        paymentState: PaymentState?
    ) -> String {
        let payment = paymentLabel(for: paymentState)
        if let quantity, let unit = normalizedUnit(unit), let pricePerUnit {
            let calculatedTotal = Int((quantity * Double(pricePerUnit)).rounded())
            return formattedNumber(quantity)
                + " " + unit
                + " × " + formattedRupiah(pricePerUnit) + "/" + unit
                + " = " + formattedRupiah(calculatedTotal)
                + " · " + payment
        }
        if let totalValue {
            return "Total " + formattedRupiah(totalValue) + " · " + payment
        }
        if let quantity, let unit = normalizedUnit(unit) {
            return formattedNumber(quantity) + " " + unit + " · Price not recorded · " + payment
        }
        return "Sale total not recorded · " + payment
    }

    static func proposalSummary(
        activityType: ActivityType?,
        cropName: String,
        quantity: Double?,
        unit: String?,
        pricePerUnit: Int?,
        totalValue: Int?,
        paymentState: PaymentState?
    ) -> String {
        let title = inboxTitle(
            for: activityType,
            cropName: cropName,
            evidenceKind: nil,
            failureMessage: activityType == nil ? "missing activity" : nil
        )
        guard activityType == .sell else { return title }
        return title + ", " + saleEquation(
            quantity: quantity,
            unit: unit,
            pricePerUnit: pricePerUnit,
            totalValue: totalValue,
            paymentState: paymentState
        )
    }

    private static func normalizedContext(_ cropName: String) -> String {
        let trimmed = cropName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unassigned" : trimmed
    }

    private static func normalizedUnit(_ unit: String?) -> String? {
        guard let unit else { return nil }
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func formattedNumber(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSize = 3
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    private static func formattedRupiah(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSize = 3
        formatter.maximumFractionDigits = 0
        return "Rp" + (formatter.string(from: NSNumber(value: value)) ?? String(value))
    }
}
