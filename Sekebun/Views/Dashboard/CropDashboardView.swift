import SwiftUI

/// One crop's dashboard, rendered from a spec.
///
/// The renderer sorts by slot before drawing, so even a degenerate spec — hand-edited,
/// reordered, or written by a different build — lands as an intentional composition
/// rather than in whatever order it happened to be stored. That is what makes it safe
/// for a prompt to choose the modules: the grammar, not the prompt, has the last word
/// on layout.
struct CropDashboardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let crop: Crop
    let modules: [ModuleInstance]

    /// Shared by the verdict and the money instrument: scrubbing the chart re-reads
    /// the sentence, so the figure and the chart stay one instrument.
    @State private var scrubbed: Date?
    @State private var selectedActivity: Activity?
    @State private var showsTuneSheet = false
    @State private var tunePrompt: String?
    /// A gap card, a block cell, or an empty state can all ask for the same thing:
    /// the record that would answer them. They all open normal capture.
    @State private var capturePrefill: CapturePrefill?

    private var context: CropDashboardContext { .make(crop: crop) }

    private var ordered: [ModuleInstance] { ModuleCatalog.ordered(modules) }

    var body: some View {
        let context = self.context
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                if crop.type != .sawit {
                    CropStageHeader(context: context)
                        .sekebunEntrance(0)
                }

                // Chrome, not a module: the questions belong to setup rather than to
                // any one reading, and they vanish as records answer them.
                DataGapCards(
                    crop: crop,
                    gaps: DataGapPresentation.open(for: crop, asOf: context.asOf),
                    onAnswer: { gap in
                        capturePrefill = DataGapPresentation.prefill(for: gap, crop: crop)
                    }
                )
                .sekebunEntrance(0)

                if ordered.isEmpty {
                    // Legacy crops are outside beta scope and keep the screen they
                    // already had rather than being force-fit into the catalog.
                    LegacyCropDetail(context: context)
                    LedgerTailModule(
                        context: context,
                        reduceMotion: reduceMotion,
                        onSelect: { selectedActivity = $0 }
                    )
                    .sekebunEntrance(4)
                } else {
                    ForEach(Array(ordered.enumerated()), id: \.offset) { index, instance in
                        moduleView(instance, context: context)
                            .sekebunEntrance(index + 1)
                    }
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 4)
            .padding(.bottom, ShellChromeMetrics.barLift(isCompact: false) + 24)
        }
        .sekebunChromeScroll()
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle(crop.name)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(SekebunHaptic.detent, trigger: scrubbedMonth(context))
        // Quiet: reshaping the screen is a rare, deliberate act, so it sits in the
        // toolbar rather than competing with the readings it rearranges.
        .toolbar {
            if !ordered.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        tunePrompt = nil
                        showsTuneSheet = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Tune dashboard")
                    .accessibilityIdentifier("crop-tune-button")
                }
            }
        }
        .sheet(item: $selectedActivity) { activity in
            ActivityRecordSheet(activity: activity, tint: crop.type.accentColor)
        }
        .sheet(isPresented: $showsTuneSheet) {
            DashboardTuneSheet(crop: crop, prefilledPrompt: tunePrompt)
        }
        .sheet(item: $capturePrefill) { prefill in
            CaptureReviewFlow(activeFarmID: crop.farmID, prefill: prefill)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    /// Scroll depth belongs to the readings in the middle of the screen. The lead
    /// carries the page and the ledger tail closes it; neither should recede.
    @ViewBuilder
    private func moduleView(_ instance: ModuleInstance, context: CropDashboardContext) -> some View {
        let slot = instance.entry?.slot
        let body = DashboardModuleBody(
            instance: instance,
            context: context,
            scrubbed: $scrubbed,
            reduceMotion: reduceMotion,
            onSelectActivity: { selectedActivity = $0 },
            onCaptureRequested: { capturePrefill = $0 },
            onOpenAttention: open(_:),
            onRecordPayment: recordPayment
        )
        if slot == .lead || slot == .ledgerTail {
            body
        } else {
            body.sekebunScrollDepth()
        }
    }

    private func recordPayment(_ follow: PaymentFollowUp) {
        capturePrefill = CapturePrefill(
            cropID: follow.cropID,
            cropName: follow.cropName,
            activityType: .transferMoney,
            suggestedText: follow.suggestedText
        )
    }

    /// An attention item either asks for a record or asks whether the screen should
    /// change shape. A stage transition is an **offer**: it prefills the tune sheet
    /// with the ask, and the owner confirms it like any other proposal. Never a swap.
    private func open(_ action: AttentionAction) {
        guard let item = context.attention.first(where: { $0.id == action.id }) else { return }
        if item.reason.opensTuneSheet {
            tunePrompt = tunePrompt(for: item)
            showsTuneSheet = true
        } else if let type = capturableType(for: item.reason) {
            capturePrefill = CapturePrefill(
                cropID: crop.id,
                cropName: crop.name,
                activityType: type,
                suggestedText: ""
            )
        }
    }

    private func tunePrompt(for item: AttentionItem) -> String? {
        switch item.reason {
        case .stageTransition:
            item.title.lowercased().contains("income")
                ? "Track whether this crop is paying"
                : "Move on to a harvest view"
        case .baselineMissing:
            nil
        default:
            nil
        }
    }

    /// The record that would answer this item. Items with no obvious record open
    /// nothing rather than opening the wrong capture.
    private func capturableType(for reason: AttentionReason) -> ActivityType? {
        switch reason {
        case .rotationGap: .harvest
        case .treatmentFollowUp, .observationSpike: .observation
        case .programPace: .clearLand
        default: nil
        }
    }

    private func scrubbedMonth(_ context: CropDashboardContext) -> Date? {
        guard let scrubbed else { return context.ledgers.last?.month }
        return (context.ledgers.last { $0.month <= scrubbed } ?? context.ledgers.last)?.month
    }
}

/// The one dispatch from a catalog entry to its drawing code.
///
/// The switch is exhaustive over `ModuleID`, which is the point: a module cannot be
/// registered in the catalog without also being drawn here, and the compiler enforces
/// the pairing that a renderer closure stored in the catalog would not.
private struct DashboardModuleBody: View {
    let instance: ModuleInstance
    let context: CropDashboardContext
    @Binding var scrubbed: Date?
    let reduceMotion: Bool
    let onSelectActivity: (Activity) -> Void
    /// A module that is waiting on a fact asks for it the same way every other part
    /// of the app does: by opening capture, prefilled.
    let onCaptureRequested: (CapturePrefill) -> Void
    let onOpenAttention: (AttentionAction) -> Void
    let onRecordPayment: (PaymentFollowUp) -> Void

    var body: some View {
        switch instance.module {
        case .verdict:
            VerdictModule(context: context, scrubbed: scrubbed, onRecordPayment: onRecordPayment)
        case .attention:
            AttentionModule(context: context, onOpen: onOpenAttention)
        case .seasonBand:
            SeasonBandModule(context: context)
        case .moneyInstrument:
            MoneyInstrumentModule(context: context, scrubbed: $scrubbed)
        case .harvestRounds:
            HarvestRoundsModule(context: context)
        case .blockBoard:
            BlockBoardModule(context: context) { cell in
                onCaptureRequested(
                    CapturePrefill(
                        cropID: context.crop.id,
                        cropName: context.crop.name,
                        activityType: .clearLand,
                        suggestedText: "Block \(cell.label) land clearing — "
                    )
                )
            }
        case .programProgress:
            ProgramProgressModule(context: context)
        case .cashflowBridge:
            CashflowBridgeModule(context: context)
        case .costBreakdown:
            CostBreakdownModule(context: context)
        case .pestWatch:
            PestWatchModule(context: context)
        case .observationSeasonality:
            ObservationSeasonalityModule(context: context)
        case .milestone:
            MilestoneModule(context: context)
        case .ledgerTail:
            LedgerTailModule(
                context: context,
                reduceMotion: reduceMotion,
                onSelect: onSelectActivity
            )
        case .durianJourney:
            DurianJourneyModule(context: context)
        case .durianCosts:
            DurianCostsModule(context: context)
        case .durianInvestment:
            DurianInvestmentModule(context: context)
        case nil:
            // A spec written by a newer build. The module is skipped rather than
            // taking the whole dashboard down; validation reports it on the next edit.
            EmptyView()
        }
    }
}

// MARK: - Header

/// Where you are and what this crop still needs. The one card that cannot be
/// rearranged away: you may reorder the instruments, never the warning light.
struct CropStageHeader: View {
    let context: CropDashboardContext

    private var crop: Crop { context.crop }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 10) {
                SekebunGlyphWell(
                    systemImage: crop.type.symbolName,
                    tint: crop.type.accentColor,
                    wash: crop.type.accentWash,
                    size: 34
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(crop.displayBlockLabel)
                        .font(SekebunTypography.rowTitle)
                    Text(crop.farm?.displayName ?? "Farm")
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                SekebunChip(title: crop.currentStage.displayName, tint: crop.type.accentColor)
            }

            SekebunRule()

            HStack(spacing: 8) {
                Image(systemName: context.nextAction?.symbolName ?? "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(context.nextAction == nil ? SekebunVisualLanguage.accent : .secondary)
                    .frame(width: 16)
                    .accessibilityHidden(true)
                Text(context.nextAction?.rowTitle ?? "Nothing outstanding")
                    .font(SekebunTypography.provenance.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                SekebunProvenanceMark(
                    text: SekebunFormatters.freshness(
                        from: context.recentActivities.first?.date,
                        relativeTo: context.asOf
                    ),
                    isStale: context.nextAction?.symbolName == "clock"
                )
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(crop.displayBlockLabel). \(crop.currentStage.displayName). "
                + "Next: \(context.nextAction?.title ?? "nothing outstanding")."
        )
    }
}
