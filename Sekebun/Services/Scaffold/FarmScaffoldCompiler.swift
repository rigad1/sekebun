import Foundation

/// Compiles an owner's description of a farm into a **proposal**.
///
/// Same guardrails as extraction: live AI only through the controlled path, a
/// deterministic template compiler when that is unavailable, and the output is
/// always a proposal object that the owner reviews — never applied state.
///
/// The template table below is both the fallback *and* the compiler's prior. Live AI
/// mainly earns its keep on block parsing, baselines, program targets, and gap
/// detection; the shape of a sensible screen is already known.
@MainActor
enum FarmScaffoldCompiler {

    /// One prefilled example the owner can start from.
    struct Template: Identifiable, Sendable {
        let id: String
        let title: String
        let prompt: String
    }

    static let templates: [Template] = [
        Template(
            id: "palm-replant",
            title: "Palm — replanting",
            prompt: "We're replanting the palm farm. 50 hectares zoned into 5 blocks of 10 ha (A–E). Right now we're clearing. I want to see clearing progress and clearing cost per block. Over the next 4 years I'll replant block by block while the old trees in the other blocks keep producing."
        ),
        Template(
            id: "palm-producing",
            title: "Palm — producing",
            prompt: "Oil palm, 24 hectares in 3 blocks of 8 ha, harvesting on a fortnightly round. I want to know whether it's paying and when the next round is due."
        ),
        Template(
            id: "durian-growing",
            title: "Durian — growing",
            prompt: "The durian has been growing two years; first harvest expected in 3 more. Until then it's fertilizer, labor, treatment, and replacing dead trees. I want cost control and pest and disease watch."
        )
    ]

    static func compile(prompt: String, asOf: Date = Date()) -> FarmScaffoldProposal {
        DeterministicScaffoldCompiler.compile(prompt: prompt, asOf: asOf)
    }
}

/// The template compiler: keyword, crop, and stage rules over the owner's own words.
///
/// Every number it produces was written in the prompt. Anything it cannot read stays
/// unset and becomes a `DataGap` — unassigned or missing stays safer than silently
/// wrong, exactly as it does in extraction.
@MainActor
enum DeterministicScaffoldCompiler {

    static func compile(prompt: String, asOf: Date) -> FarmScaffoldProposal {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()
        var origins: [String: ScaffoldFieldOrigin] = [:]

        let type = cropType(in: lower)
        origins["crop"] = mentionsCropByName(lower) ? .observed : .inferred

        let areaHa = hectares(in: lower)
        if areaHa != nil { origins["area"] = .observed }

        let blockPlan = blockPlan(in: lower, totalAreaHa: areaHa)
        if blockPlan != nil { origins["blocks"] = .observed }

        let treeCount = trees(in: lower)
        if treeCount != nil { origins["trees"] = .observed }

        let isReplanting = ["replant", "tanam ulang", "replanting"].contains { lower.contains($0) }
        let isClearing = ["clearing", "land clearing", "buka lahan"].contains { lower.contains($0) }
        let stage = stage(in: lower, isClearing: isClearing, isReplanting: isReplanting, type: type)
        origins["stage"] = mentionsStageWord(lower) ? .observed : .inferred

        let cropAreaHa = blockPlan.map { Double($0.count) * $0.areaEach } ?? areaHa
        let crop = ScaffoldCrop(
            type: type,
            name: type.displayName,
            areaHa: cropAreaHa,
            treeCount: treeCount,
            stage: stage,
            estimatedHarvestDate: estimatedFirstHarvest(in: lower, asOf: asOf, type: type, stage: stage)
        )
        if crop.estimatedHarvestDate != nil { origins["firstHarvest"] = .inferred }

        let blocks: [ScaffoldBlock] = blockPlan.map { plan in
            plan.labels.map { label in
                ScaffoldBlock(cropRef: crop.id, label: label, areaHa: plan.areaEach)
            }
        } ?? []

        let program = program(
            in: lower,
            asOf: asOf,
            crop: crop,
            isReplanting: isReplanting,
            totalAreaHa: cropAreaHa
        )
        if program != nil { origins["program"] = .observed }

        let baselines = baselines(in: text, blocks: blocks)
        let gaps = dataGaps(
            lower: lower,
            crop: crop,
            blocks: blocks,
            program: program,
            baselines: baselines,
            asOf: asOf
        )

        let dashboard = dashboardProposal(
            crop: crop,
            hasBlocks: !blocks.isEmpty,
            hasProgram: program != nil,
            prompt: text,
            gaps: gaps
        )

        return FarmScaffoldProposal(
            prompt: text,
            farmName: farmName(in: text, type: type),
            location: nil,
            crops: [crop],
            blocks: blocks,
            program: program,
            baselines: baselines,
            dashboard: dashboard,
            dataGaps: gaps,
            fieldOrigins: origins,
            mode: "deterministic-template"
        )
    }

    // MARK: - Crop and stage

    private static func cropType(in lower: String) -> CropType {
        if ["durian"].contains(where: lower.contains) { return .durian }
        return .sawit
    }

    private static func mentionsCropByName(_ lower: String) -> Bool {
        ["durian", "palm", "sawit", "kelapa sawit"].contains { lower.contains($0) }
    }

    private static func mentionsStageWord(_ lower: String) -> Bool {
        ["clearing", "replant", "growing", "harvest", "panen", "producing", "berbuah", "tanam"]
            .contains { lower.contains($0) }
    }

    private static func stage(
        in lower: String,
        isClearing: Bool,
        isReplanting: Bool,
        type: CropType
    ) -> CropStage {
        if isClearing { return .preparation }
        if isReplanting { return .preparation }
        if ["growing", "muda", "belum berbuah", "young"].contains(where: lower.contains) { return .growing }
        if ["harvest", "panen", "producing", "berproduksi"].contains(where: lower.contains) {
            return .harvest
        }
        return type == .durian ? .growing : .harvest
    }

    // MARK: - Numbers

    /// A total area, in hectares. Only read when the prompt writes the unit.
    static func hectares(in lower: String) -> Double? {
        firstNumber(
            in: lower,
            pattern: #"(\d+(?:[.,]\d+)?)\s*(?:hectares|hectare|hektar|ha)\b"#
        )
    }

    static func trees(in lower: String) -> Int? {
        firstNumber(in: lower, pattern: #"(\d+(?:[.,]\d+)?)\s*(?:trees|tree|pohon)\b"#)
            .map { Int($0.rounded()) }
    }

    struct BlockPlan: Equatable, Sendable {
        var count: Int
        var areaEach: Double
        var labels: [String]
    }

    /// "5 blocks of 10 ha (A–E)" — the count, the size, and the labels, each read
    /// only where the prompt states it. Labels the prompt does not give are lettered
    /// from A, which is a naming convention rather than a claim about the land.
    static func blockPlan(in lower: String, totalAreaHa: Double?) -> BlockPlan? {
        guard let count = firstNumber(
            in: lower,
            pattern: #"(\d+)\s*(?:blocks|block|blok|zones|zone)\b"#
        ).map({ Int($0) }), count > 0, count <= 60 else { return nil }

        let stated = firstNumber(
            in: lower,
            pattern: #"(?:blocks|block|blok|zones|zone)\s*(?:of|@|sebesar)?\s*(\d+(?:[.,]\d+)?)\s*(?:hectares|hectare|hektar|ha)\b"#
        )
        let areaEach = stated
            ?? totalAreaHa.map { $0 / Double(count) }
            ?? 0

        return BlockPlan(
            count: count,
            areaEach: areaEach,
            labels: labels(in: lower, count: count)
        )
    }

    /// "(A–E)" or "(A-E)" gives an explicit range; otherwise letters from A.
    private static func labels(in lower: String, count: Int) -> [String] {
        let normalized = lower
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
        if let match = firstMatch(in: normalized, pattern: #"\(\s*([a-z])\s*-\s*([a-z])\s*\)"#),
           let startScalar = match.0.unicodeScalars.first,
           let endScalar = match.1.unicodeScalars.first,
           startScalar.value <= endScalar.value {
            let letters = (startScalar.value...endScalar.value)
                .compactMap { Unicode.Scalar($0).map { String(Character($0)).uppercased() } }
            if letters.count == count { return letters }
        }
        let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        return (0..<count).map { index in
            index < alphabet.count
                ? String(Array(alphabet)[index])
                : "\(index + 1)"
        }
    }

    /// "over the next 4 years" → a horizon. Nothing is assumed when it is absent.
    static func horizonYears(in lower: String) -> Int? {
        firstNumber(
            in: lower,
            pattern: #"(?:over|within|in)\s+(?:the\s+)?(?:next\s+)?(\d+)\s*(?:years|year|tahun)\b"#
        ).map { Int($0) } ?? wordHorizon(in: lower)
    }

    private static func wordHorizon(in lower: String) -> Int? {
        let words: [(String, Int)] = [
            ("two years", 2), ("three years", 3), ("four years", 4), ("five years", 5)
        ]
        for (word, value) in words where lower.contains(word) { return value }
        return nil
    }

    private static func estimatedFirstHarvest(
        in lower: String,
        asOf: Date,
        type: CropType,
        stage: CropStage
    ) -> Date? {
        guard type == .durian, stage == .growing || stage == .preparation else { return nil }
        // "first harvest expected in 3 more" — the years until the crop produces.
        let years = firstNumber(
            in: lower,
            pattern: #"(?:first harvest|berbuah|produce|produces|panen pertama)[^.]{0,40}?(\d+)"#
        ).map { Int($0) }
            ?? firstNumber(
                in: lower,
                pattern: #"(?:in|dalam)\s+(\d+)\s*(?:more|lagi|years|year|tahun)"#
            ).map { Int($0) }
        guard let years, years > 0, years <= 15 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        return calendar.date(byAdding: .year, value: years, to: asOf)
    }

    // MARK: - Program

    private static func program(
        in lower: String,
        asOf: Date,
        crop: ScaffoldCrop,
        isReplanting: Bool,
        totalAreaHa: Double?
    ) -> ScaffoldProgram? {
        guard isReplanting, let years = horizonYears(in: lower), years > 0 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        guard let end = calendar.date(byAdding: .year, value: years, to: asOf) else { return nil }

        // Targets are the owner's own horizon divided evenly. An even split is a
        // stated assumption, not a plan the app invented — the review screen says so
        // and the targets are editable afterwards.
        let area = totalAreaHa ?? 0
        let perPeriod = area > 0 ? area / Double(years) : 0
        var targets: [ProgramTarget] = []
        for index in 0..<years {
            guard let start = calendar.date(byAdding: .year, value: index, to: asOf),
                  let finish = calendar.date(byAdding: .year, value: index + 1, to: asOf)
            else { continue }
            targets.append(
                ProgramTarget(
                    periodStart: start,
                    periodEnd: finish,
                    metric: ProgramTarget.Metric.replantedHa.rawValue,
                    target: perPeriod,
                    blockIDs: nil
                )
            )
        }

        let areaLabel = area > 0
            ? "\(area.formatted(.number.precision(.fractionLength(0...1)))) ha"
            : "the block"
        return ScaffoldProgram(
            name: "Replant \(areaLabel) over \(years) years",
            kind: "replant",
            startDate: asOf,
            endDate: end,
            targets: targets
        )
    }

    // MARK: - Baselines

    /// "Block A is already 30% cleared" / "Blok B sudah 3 ha dibuka".
    ///
    /// Only produced when the prompt names both the block and the amount. A baseline
    /// the prompt did not state becomes a question instead.
    static func baselines(in text: String, blocks: [ScaffoldBlock]) -> [ScaffoldBaseline] {
        guard !blocks.isEmpty else { return [] }
        let lower = text.lowercased()
        var found: [ScaffoldBaseline] = []

        for block in blocks {
            let label = block.label.lowercased()
            let patterns = [
                #"(?:block|blok)\s*"# + NSRegularExpression.escapedPattern(for: label)
                    + #"[^.]{0,40}?(\d+(?:[.,]\d+)?)\s*%"#,
                #"(?:block|blok)\s*"# + NSRegularExpression.escapedPattern(for: label)
                    + #"[^.]{0,40}?(\d+(?:[.,]\d+)?)\s*(?:hectares|hectare|hektar|ha)\b"#
            ]
            for (index, pattern) in patterns.enumerated() {
                guard let value = firstNumber(in: lower, pattern: pattern) else { continue }
                let hectares = index == 0 ? block.areaHa * value / 100 : value
                guard hectares > 0 else { continue }
                found.append(
                    ScaffoldBaseline(
                        blockRef: block.id,
                        metric: ProgramTarget.Metric.clearedHa.rawValue,
                        value: min(hectares, block.areaHa),
                        quotedSpan: quotedSpan(in: text, around: block.label) ?? text
                    )
                )
                break
            }
        }
        return found
    }

    private static func quotedSpan(in text: String, around label: String) -> String? {
        let sentences = text.components(separatedBy: CharacterSet(charactersIn: ".;\n"))
        return sentences.first {
            $0.lowercased().contains("block \(label.lowercased())")
                || $0.lowercased().contains("blok \(label.lowercased())")
        }?.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Gaps

    private static func dataGaps(
        lower: String,
        crop: ScaffoldCrop,
        blocks: [ScaffoldBlock],
        program: ScaffoldProgram?,
        baselines: [ScaffoldBaseline],
        asOf: Date
    ) -> [DataGap] {
        var gaps: [DataGap] = []
        let baselineBlocks = Set(baselines.map(\.blockRef))

        if program != nil || crop.stage == .preparation {
            // One question, not one per zone. Five near-identical cards is the form
            // this replaces; the block board's own empty states name the individual
            // blocks that are still waiting.
            let unanswered = blocks.filter { !baselineBlocks.contains($0.id) }
            if let only = unanswered.first, unanswered.count == 1 {
                gaps.append(
                    DataGap(
                        id: "cleared-\(only.label)",
                        question: "How much of Block \(only.label) is already cleared?",
                        suggestedText: "Block \(only.label) land clearing — hectares done so far",
                        activityType: .clearLand,
                        blockLabel: only.label,
                        askedAt: asOf
                    )
                )
            } else if !unanswered.isEmpty {
                gaps.append(
                    DataGap(
                        id: "cleared-baseline",
                        question: "How much of each block is already cleared?",
                        suggestedText: "Land clearing done so far: ",
                        activityType: .clearLand,
                        askedAt: asOf
                    )
                )
            }
            if !blocks.isEmpty {
                gaps.append(
                    DataGap(
                        id: "producing-blocks",
                        question: "Which blocks are still producing?",
                        suggestedText: "Blocks still harvesting: ",
                        activityType: .harvest,
                        askedAt: asOf
                    )
                )
            }
        }

        if crop.type == .durian, crop.treeCount == nil {
            gaps.append(
                DataGap(
                    id: "tree-count",
                    question: "How many trees are planted?",
                    suggestedText: "Trees planted: ",
                    activityType: .observation,
                    askedAt: asOf
                )
            )
        }

        if crop.estimatedHarvestDate == nil, crop.stage == .growing {
            gaps.append(
                DataGap(
                    id: "first-harvest",
                    question: "When do you expect the first harvest?",
                    suggestedText: "First harvest expected around ",
                    activityType: .observation,
                    askedAt: asOf
                )
            )
        }

        // Cap the stack: five questions is a form, and a form is what this replaces.
        return Array(gaps.prefix(5))
    }

    // MARK: - Dashboard

    private static func dashboardProposal(
        crop: ScaffoldCrop,
        hasBlocks: Bool,
        hasProgram: Bool,
        prompt: String,
        gaps: [DataGap]
    ) -> DashboardProposal {
        let modules = DefaultDashboards.modules(
            cropType: crop.type,
            stage: crop.stage,
            hasProgram: hasProgram,
            hasBlocks: hasBlocks
        )
        let rationale = Dictionary(
            uniqueKeysWithValues: modules.compactMap { instance -> (String, String)? in
                guard let entry = instance.entry else { return nil }
                return (instance.moduleID, entry.whenUseful)
            }
        )
        return DashboardProposal(
            goal: goal(for: crop, hasProgram: hasProgram, prompt: prompt),
            modules: modules,
            changes: [],
            rationale: rationale,
            dataGaps: gaps
        )
    }

    /// The owner's words, normalized. When they said what they want to see, that
    /// sentence *is* the goal; otherwise the template's own description stands in.
    private static func goal(for crop: ScaffoldCrop, hasProgram: Bool, prompt: String) -> String {
        let sentences = prompt.components(separatedBy: CharacterSet(charactersIn: ".;\n"))
        if let stated = sentences.first(where: {
            let lower = $0.lowercased()
            return lower.contains("i want") || lower.contains("saya ingin") || lower.contains("i'd like")
        }) {
            var trimmed = stated.trimmingCharacters(in: .whitespaces)
            for prefix in ["I want to see ", "I want ", "I'd like to see ", "I'd like "] {
                if trimmed.lowercased().hasPrefix(prefix.lowercased()) {
                    trimmed = String(trimmed.dropFirst(prefix.count))
                    break
                }
            }
            if !trimmed.isEmpty {
                return trimmed.prefix(1).uppercased() + trimmed.dropFirst()
            }
        }
        switch crop.type {
        case .sawit:
            return hasProgram
                ? "Track the replant: land cleared, plan pace, and whether production funds it"
                : "Track whether this block is paying and when the next round is due"
        case .durian:
            return "Control cost and watch pests until the first harvest"
        case .kopi, .padi:
            return "Track this crop"
        }
    }

    // MARK: - Naming

    private static func farmName(in text: String, type: CropType) -> String {
        "\(type.displayName) farm"
    }

    // MARK: - Regex support

    private static func firstNumber(in text: String, pattern: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text)
        else { return nil }
        return Double(text[range].replacingOccurrences(of: ",", with: "."))
    }

    private static func firstMatch(in text: String, pattern: String) -> (String, String)? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 2,
              let first = Range(match.range(at: 1), in: text),
              let second = Range(match.range(at: 2), in: text)
        else { return nil }
        return (String(text[first]), String(text[second]))
    }
}
