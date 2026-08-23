import SwiftData
import SwiftUI

/// The scaffold receipt.
///
/// The same comparison pattern Review already uses, not a form: the owner's prompt
/// verbatim on top, and beneath it the proposed structure as a printed receipt —
/// farm line, crop line, a mini block board, the program in one sentence, and the
/// dashboard as a stacked list of module names. Field-origin marks beside each,
/// one legend. Confirm creates everything in one transaction.
struct FarmScaffoldReviewView: View {
    @Environment(\.modelContext) private var modelContext

    let proposal: FarmScaffoldProposal
    let onBack: () -> Void
    let onCreated: (UUID) -> Void

    @State private var errorMessage: String?
    @State private var isCreating = false

    private var crop: ScaffoldCrop? { proposal.crops.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                promptCard
                structureReceipt
                if let program = proposal.program { programCard(program) }
                dashboardCard
                if !proposal.dataGaps.isEmpty { gapsCard }
                legend
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.vertical, 12)
            .padding(.bottom, 24)
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Review farm")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { actionBar }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Edit prompt") { onBack() }
            }
        }
    }

    // MARK: - The owner's words

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("You said")
            Text(proposal.prompt)
                .font(SekebunTypography.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(SekebunVisualLanguage.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sekebunGlassCard()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - The proposal

    private var structureReceipt: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Sekebun proposes")
            VStack(spacing: 0) {
                receiptRow(
                    "Farm",
                    value: proposal.farmName,
                    origin: proposal.origin("crop")
                )
                if let crop {
                    SekebunRule()
                    receiptRow(
                        "Crop",
                        value: "\(crop.name) · \(crop.stage.displayName)",
                        origin: proposal.origin("stage")
                    )
                    if let area = crop.areaHa, area > 0 {
                        SekebunRule()
                        receiptRow(
                            "Area",
                            value: area.formatted(.number.precision(.fractionLength(0...1))) + " ha",
                            origin: proposal.origin("area")
                        )
                    }
                    if let trees = crop.treeCount {
                        SekebunRule()
                        receiptRow("Trees", value: trees.formatted(), origin: proposal.origin("trees"))
                    }
                    if let firstHarvest = crop.estimatedHarvestDate {
                        SekebunRule()
                        receiptRow(
                            "Est. first harvest",
                            value: SekebunFormatters.fullDate.string(from: firstHarvest),
                            origin: proposal.origin("firstHarvest")
                        )
                    }
                }
                if !proposal.blocks.isEmpty {
                    SekebunRule()
                    blockPreview
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.cardPadding)
            .sekebunPanel()
        }
    }

    /// A mini block board: the same squares the dashboard will draw, empty because
    /// no land has been recorded yet.
    private var blockPreview: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: ScaffoldFieldOrigin.observed == proposal.origin("blocks")
                    ? "eye" : "sparkles")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 12)
                    .accessibilityHidden(true)
                Text("Blocks")
                    .font(SekebunTypography.rowTitle)
                Spacer(minLength: 8)
                Text("\(proposal.blocks.count) × \(areaEachLabel)")
                    .font(SekebunTypography.data)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 5),
                spacing: 5
            ) {
                ForEach(proposal.blocks) { block in
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(SekebunVisualLanguage.surfaceSunken)
                            .overlay {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(SekebunVisualLanguage.rule, lineWidth: 0.5)
                            }
                            .frame(height: 26)
                        Text(block.label)
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(proposal.blocks.count) blocks of \(areaEachLabel): "
                + proposal.blocks.map(\.label).joined(separator: ", ")
        )
    }

    private var areaEachLabel: String {
        let area = proposal.blocks.first?.areaHa ?? 0
        return area.formatted(.number.precision(.fractionLength(0...1))) + " ha"
    }

    private func programCard(_ program: ScaffoldProgram) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Program")
            VStack(alignment: .leading, spacing: 4) {
                Text(program.name)
                    .font(SekebunTypography.rowTitle)
                Text(
                    "\(program.targets.count) periods · "
                        + (program.targets.first.map {
                            $0.target.formatted(.number.precision(.fractionLength(0...1))) + " ha each"
                        } ?? "no targets yet")
                )
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                Text("An even split across the horizon you gave. You can change the targets later.")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SekebunVisualLanguage.cardPadding)
            .sekebunPanel()
        }
    }

    private var dashboardCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Dashboard")
            VStack(alignment: .leading, spacing: 0) {
                Text(proposal.dashboard.goal)
                    .font(SekebunTypography.rowTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)

                ForEach(Array(proposal.dashboard.modules.enumerated()), id: \.offset) { index, instance in
                    if index > 0 { SekebunRule() }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(instance.entry?.name ?? instance.moduleID)
                            .font(SekebunTypography.rowTitle)
                        // The module's "why", not its size class. The owner is deciding
                        // whether this belongs on their dashboard, and "lead" or "rows"
                        // answers nothing — those are styling facts for the renderer.
                        if let whenUseful = instance.entry?.whenUseful {
                            Text(whenUseful)
                                .font(SekebunTypography.provenance)
                                .foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SekebunVisualLanguage.cardPadding)
            .sekebunPanel()
        }
    }

    private var gapsCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Sekebun will ask")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(proposal.dataGaps.enumerated()), id: \.offset) { index, gap in
                    if index > 0 { SekebunRule() }
                    HStack(spacing: 8) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 14)
                            .accessibilityHidden(true)
                        Text(gap.question)
                            .font(SekebunTypography.caption)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SekebunVisualLanguage.cardPadding)
            .sekebunPanel()

            Text("These stay questions rather than guesses. They appear on the new dashboard and are answered by recording, not by filling a form.")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                Image(systemName: "eye").font(.system(size: 8, weight: .medium))
                Text("read from your description")
            }
            HStack(spacing: 4) {
                Image(systemName: "sparkles").font(.system(size: 8, weight: .medium))
                Text("proposed")
            }
        }
        .font(SekebunTypography.provenance)
        .foregroundStyle(.tertiary)
    }

    // MARK: - Rows

    private func receiptRow(_ title: String, value: String, origin: ScaffoldFieldOrigin) -> some View {
        HStack(spacing: 8) {
            Image(systemName: origin == .observed ? "eye" : "sparkles")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(width: 12)
                .accessibilityHidden(true)
            Text(title)
                .font(SekebunTypography.rowTitle)
            Spacer(minLength: 8)
            Text(value)
                .font(SekebunTypography.data)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(value), \(origin == .observed ? "read from your description" : "proposed")")
    }

    // MARK: - Actions

    private var actionBar: some View {
        VStack(spacing: 6) {
            if let errorMessage {
                Text(errorMessage)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(SekebunVisualLanguage.signal)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                create()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                    Text("Create farm")
                        .font(SekebunTypography.rowTitleStrong)
                }
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(
                    SekebunVisualLanguage.accent,
                    in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous)
                )
            }
            .buttonStyle(SekebunPressStyle())
            .disabled(isCreating)
            .accessibilityIdentifier("scaffold-confirm-button")
        }
        .padding(.horizontal, SekebunVisualLanguage.screenInset)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func create() {
        guard !isCreating else { return }
        isCreating = true
        errorMessage = nil
        do {
            let result = try FarmScaffoldApplier.apply(proposal, in: modelContext, at: DemoClock.asOf)
            onCreated(result.farm.id)
        } catch {
            errorMessage = error.localizedDescription
            isCreating = false
        }
    }
}
