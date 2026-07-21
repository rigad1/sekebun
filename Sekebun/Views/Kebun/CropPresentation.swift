import SwiftUI

extension CropType {
    /// Stable presentation order follows the owner's mental model: primary income
    /// crop first, then the crops that need seasonal attention.
    var presentationOrder: Int {
        switch self {
        case .sawit: 0
        case .durian: 1
        case .kopi: 2
        case .padi: 3
        }
    }

    var displayName: String {
        switch self {
        case .durian: "Durian"
        case .kopi: "Arabica coffee"
        case .sawit: "Oil palm"
        case .padi: "Rice"
        }
    }

    var symbolName: String {
        switch self {
        case .durian: "tree.fill"
        case .kopi: "cup.and.saucer.fill"
        case .sawit: "leaf.fill"
        case .padi: "laurel.leading"
        }
    }

    var accentColor: Color {
        switch self {
        case .durian: .orange
        case .kopi: .brown
        case .sawit: .green
        case .padi: .yellow
        }
    }

    var nextAction: String {
        switch self {
        case .durian: "Schedule fungicide treatment"
        case .kopi: "Follow up payment"
        case .sawit: "Fertilizer required · Rp60M"
        case .padi: "Check water level"
        }
    }
}

extension Crop {
    /// Fixture data retains its source wording, while English-only chrome presents
    /// Indonesian "Blok" labels consistently as "Block".
    var displayBlockLabel: String {
        guard blockLabel.lowercased().hasPrefix("blok") else { return blockLabel }
        return "Block" + blockLabel.dropFirst(4)
    }
}

extension CropStage {
    var displayName: String {
        switch self {
        case .preparation: "Preparation"
        case .growing: "Growing"
        case .flowering: "Flowering"
        case .fruiting: "Fruiting"
        case .harvest: "Harvest"
        case .offSeason: "Off-season"
        }
    }
}

extension ActivityType {
    var displayName: String {
        switch self {
        case .sell: "Sale"
        case .fertilize: "Fertilizing"
        case .harvest: "Harvest"
        case .spray: "Spraying"
        case .trim: "Trimming"
        case .buyInput: "Input purchase"
        case .transferMoney: "Money transfer"
        case .observation: "Observation"
        }
    }

    var symbolName: String {
        switch self {
        case .sell: "banknote"
        case .fertilize: "drop"
        case .harvest: "basket"
        case .spray: "sprinkler.and.droplets"
        case .trim: "scissors"
        case .buyInput: "cart"
        case .transferMoney: "arrow.left.arrow.right"
        case .observation: "eye"
        }
    }
}

enum SekebunFormatters {
    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    static let fullDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    static func rupiah(_ amount: Int) -> String {
        if amount >= 1_000_000 {
            let millions = Double(amount) / 1_000_000
            return String(format: "Rp %.2fM", millions)
        }
        return "Rp \(amount.formatted(.number.grouping(.automatic)))"
    }

    static func compactRupiah(_ amount: Int) -> String {
        let absolute = abs(amount)
        let sign = amount < 0 ? "−" : ""
        if absolute >= 1_000_000 {
            return "\(sign)Rp\((Double(absolute) / 1_000_000).formatted(.number.precision(.fractionLength(0...1))))M"
        }
        if absolute >= 1_000 {
            return "\(sign)Rp\((Double(absolute) / 1_000).formatted(.number.precision(.fractionLength(0))))k"
        }
        return "\(sign)Rp\(absolute)"
    }

    static func freshness(from date: Date?, relativeTo reference: Date = Date()) -> String {
        guard let date else { return "No evidence" }
        let days = max(0, Calendar.current.dateComponents([.day], from: date, to: reference).day ?? 0)
        switch days {
        case 0: return "Today"
        case 1: return "1 day ago"
        default: return "\(days) days ago"
        }
    }
}
