import SwiftUI

extension CropType {
    var displayName: String {
        switch self {
        case .durian: "Durian"
        case .kopi: "Arabica coffee"
        case .sawit: "Oil palm"
        case .padi: "Rice"
        }
    }

    /// Short label for dense rows where the block already supplies context.
    var shortName: String {
        switch self {
        case .durian: "Durian"
        case .kopi: "Coffee"
        case .sawit: "Palm"
        case .padi: "Rice"
        }
    }

    /// The Farm tab owns `leaf`, so `tree.fill` stays free for durian.
    var symbolName: String {
        switch self {
        case .durian: "tree.fill"
        case .kopi: "cup.and.saucer.fill"
        case .sawit: "leaf.fill"
        case .padi: "laurel.leading"
        }
    }

    /// Crop identity, never status. Palm carries the app accent; durian its own hue.
    var accentColor: Color {
        switch self {
        case .durian: SekebunVisualLanguage.durian
        case .kopi: .brown
        case .sawit: SekebunVisualLanguage.accent
        case .padi: .yellow
        }
    }

    var accentWash: Color {
        switch self {
        case .durian: SekebunVisualLanguage.durianWash
        case .kopi: Color.brown.opacity(0.14)
        case .sawit: SekebunVisualLanguage.accentWash
        case .padi: Color.yellow.opacity(0.14)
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

extension Block {
    /// Fixture and owner wording keeps its "Blok" spelling in evidence; English-only
    /// chrome reads "Block A" whether the label is "A" or "Blok A".
    var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("blok") {
            return "Block" + trimmed.dropFirst(4)
        }
        if trimmed.lowercased().hasPrefix("block") {
            return trimmed
        }
        return "Block " + trimmed
    }

    /// `10 ha`, `2.5 ha` — a tenth only when it carries information.
    var areaLabel: String {
        let rounded = (areaHa * 10).rounded() / 10
        let digits = rounded == rounded.rounded() ? 0 : 1
        return rounded.formatted(.number.precision(.fractionLength(digits))) + " ha"
    }
}

extension Farm {
    /// Chrome shows the farm's own name; a trailing locality that the Farm already
    /// reports separately is dropped so the name never reads as a duplicated label.
    var displayName: String {
        let locality = location.split(separator: ",").first
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? location
        for separator in [" — ", " - ", " – "] {
            let suffix = separator + locality
            if name.hasSuffix(suffix) {
                return String(name.dropLast(suffix.count))
            }
        }
        return name
    }

    /// Synthetic fixture farms are labelled rather than silently presented as real.
    var isDemo: Bool { isSynthetic }

    var initials: String {
        let words = displayName.split(whereSeparator: { $0.isWhitespace || $0 == "—" || $0 == "-" })
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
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
        case .clearLand: "Land clearing"
        case .plant: "Planting"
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
        case .clearLand: "square.dashed"
        case .plant: "leaf.circle"
        }
    }
}

/// Chrome-only text repair. Source evidence is always rendered verbatim; these
/// helpers exist so summaries and row previews do not leak fixture bookkeeping.
enum SekebunText {
    /// Removes a leading synthetic-fixture tag such as `[DATA DEMO SINTETIS CP8]`.
    static func withoutFixtureTag(_ text: String?) -> String? {
        guard let text else { return nil }
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasPrefix("["), let close = trimmed.firstIndex(of: "]") {
            trimmed = String(trimmed[trimmed.index(after: close)...])
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// One implementation per unit. Money, weight, dates, and freshness each have a
/// single rendering so the same fact never appears in two shapes.
enum SekebunFormatters {

    // MARK: - Money

    /// The everyday money format: `Rp126M`, `Rp4.3M`, `Rp640k`, `Rp850`, `−Rp4.3M`.
    /// A tenth appears only when it carries information — a trailing `.0` is false
    /// precision that also costs two characters in every column.
    static func money(_ amount: Int) -> String {
        let magnitude = abs(amount)
        let sign = amount < 0 ? "\u{2212}" : ""
        if magnitude >= 1_000_000 {
            let millions = (Double(magnitude) / 1_000_000 * 10).rounded() / 10
            let digits = millions == millions.rounded() ? 0 : 1
            return sign + "Rp" + millions.formatted(.number.precision(.fractionLength(digits)).locale(posix)) + "M"
        }
        if magnitude >= 1_000 {
            let thousands = Double(magnitude) / 1_000
            return sign + "Rp" + thousands.formatted(.number.precision(.fractionLength(0)).locale(posix)) + "k"
        }
        return sign + "Rp" + magnitude.formatted(.number.locale(posix))
    }

    /// Full precision, for record sheets and spoken accessibility values only.
    /// Grouped with `en_US` rather than POSIX, which carries no grouping separator.
    static func moneyExact(_ amount: Int) -> String {
        let magnitude = abs(amount)
        let sign = amount < 0 ? "\u{2212}" : ""
        return sign + "Rp" + magnitude.formatted(.number.grouping(.automatic).locale(grouped))
    }

    // MARK: - Weight

    /// `45.0 t` at and above a tonne, `1,840 kg` below it.
    static func weight(kilograms: Double) -> String {
        if abs(kilograms) >= 1_000 {
            let tonnes = kilograms / 1_000
            return tonnes.formatted(.number.precision(.fractionLength(1)).locale(posix)) + " t"
        }
        return kilograms.formatted(.number.precision(.fractionLength(0)).locale(posix)) + " kg"
    }

    // MARK: - Dates

    /// `18 Jul` in the reference year, `18 Jul '25` outside it.
    static func day(_ date: Date, relativeTo reference: Date = Date()) -> String {
        let calendar = localCalendar
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: reference)
        return sameYear ? shortDate.string(from: date) : shortDateWithYear.string(from: date)
    }

    /// Freshness as a compact age: `now`, `4h`, `3d`, `19d`.
    static func freshness(from date: Date?, relativeTo reference: Date = Date()) -> String {
        guard let date else { return "No evidence" }
        let calendar = localCalendar
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: reference)
        ).day ?? 0
        if days >= 1 { return "\(days)d" }
        let hours = calendar.dateComponents([.hour], from: date, to: reference).hour ?? 0
        if hours >= 1 { return "\(hours)h" }
        return "now"
    }

    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    static let shortDateWithYear: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "d MMM ''yy"
        return formatter
    }()

    static let fullDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    static let monthName: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "MMMM"
        return formatter
    }()

    // MARK: - Transitional aliases

    static func rupiah(_ amount: Int) -> String { moneyExact(amount) }
    static func compactRupiah(_ amount: Int) -> String { money(amount) }

    // MARK: - Support

    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let grouped = Locale(identifier: "en_US")

    private static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        return calendar
    }
}
