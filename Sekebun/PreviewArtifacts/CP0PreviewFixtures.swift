import Foundation

struct PreviewAttention: Identifiable {
    let id: String
    let title: String
    let reason: String
    let owner: String
    let due: String
    let evidence: String
    let isPrimary: Bool
}

struct PreviewCropOperation: Identifiable {
    let id: String
    let name: String
    let block: String
    let state: String
    let nextAction: String
    let freshness: String
}

struct PreviewEvidence: Identifiable {
    let id: String
    let title: String
    let detail: String
    let time: String
    let symbol: String
}

enum CP0PreviewFixtures {
    static let asOfLabel = "Saturday, 18 July"
    static let farmName = "Kebun Keluarga · Demo Region"

    static let attention: [PreviewAttention] = [
        .init(
            id: "durian-spray",
            title: "Check durian flower spray",
            reason: "18 days since the last spray during flowering.",
            owner: "Field Manager",
            due: "Due today",
            evidence: "Field note · 3 days ago",
            isPrimary: true
        ),
        .init(
            id: "coffee-pick",
            title: "Confirm next coffee picking day",
            reason: "Harvest window is active; last pick was 6 days ago.",
            owner: "Farm Administrator",
            due: "Due tomorrow",
            evidence: "Weight note · 6 days ago",
            isPrimary: false
        ),
        .init(
            id: "coffee-payment",
            title: "Follow up coffee payment",
            reason: "Rp 15.33M sale is recorded but not marked paid.",
            owner: "Farm Owner",
            due: "Open",
            evidence: "WhatsApp · 4 days ago",
            isPrimary: false
        )
    ]

    static let cropOperations: [PreviewCropOperation] = [
        .init(
            id: "durian",
            name: "Durian",
            block: "A & B",
            state: "Flowering",
            nextAction: "Spray check today",
            freshness: "3d"
        ),
        .init(
            id: "kopi",
            name: "Coffee",
            block: "C",
            state: "Harvest",
            nextAction: "Plan picking",
            freshness: "4d"
        ),
        .init(
            id: "sawit",
            name: "Oil palm",
            block: "D & E",
            state: "Harvest",
            nextAction: "Next cycle in 11d",
            freshness: "1d"
        ),
        .init(
            id: "padi",
            name: "Rice",
            block: "F",
            state: "Growing",
            nextAction: "Inspect water level",
            freshness: "8d"
        )
    ]

    static let recentEvidence: [PreviewEvidence] = [
        .init(
            id: "sawit-sale",
            title: "Oil palm sale · 1,200 kg",
            detail: "Confirmed from WhatsApp · Field Coordinator",
            time: "Yesterday",
            symbol: "message"
        ),
        .init(
            id: "durian-note",
            title: "Durian flower observation",
            detail: "Photo · Blok B",
            time: "3d",
            symbol: "photo"
        )
    ]
}
