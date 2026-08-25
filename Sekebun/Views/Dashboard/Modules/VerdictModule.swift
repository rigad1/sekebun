import SwiftUI

/// The sentence, the figure, and the receipt behind it.
///
/// Deliberately not a card. Three surfaces stacked in a row read as a template; this
/// block sits on the canvas so the 28pt figure has nothing competing with it, and the
/// hairline above the receipt is the only structure it needs.
///
/// This is the screen's one `metricHero`. Every other module tops out at `metric`.
struct VerdictModule: View {
    let context: CropDashboardContext
    /// The month under the finger on the money instrument, so scrubbing a chart
    /// re-reads the verdict rather than showing a second view of the same table.
    let scrubbed: Date?
    var onRecordPayment: (PaymentFollowUp) -> Void = { _ in }

    private var displayed: CropMonthLedger? {
        guard let scrubbed else { return context.ledgers.last }
        return context.ledgers.last { $0.month <= scrubbed } ?? context.ledgers.last
    }

    private var isHistoric: Bool {
        scrubbed != nil && displayed?.month != context.ledgers.last?.month
    }

    private var payment: PaymentFollowUp? {
        guard !isHistoric else { return nil }
        return context.actions.first(where: { $0.cropID == context.crop.id })?.payment
    }

    var body: some View {
        if let ledger = displayed {
            content(ledger: ledger)
        } else {
            DashboardEmptyState(
                title: "Nothing recorded yet",
                message: ModuleCatalog.entry(for: .verdict)?.emptyState ?? ""
            )
        }
    }

    private func content(ledger: CropMonthLedger) -> some View {
        // Scrubbing back to a past month reads that month's money, not today's
        // outstanding decisions — those belong to now.
        let verdict = isHistoric
            ? CropLedgerPresentation.verdict(
                for: ledger,
                subject: context.crop.displayBlockLabel,
                asOf: context.asOf
            )
            : CropLedgerPresentation.leadVerdict(
                for: ledger,
                subject: context.crop.displayBlockLabel,
                asOf: context.asOf,
                actions: context.actions
            )
        return VStack(alignment: .leading, spacing: 16) {
            if context.crop.type == .sawit {
                palmLead(ledger: ledger, verdict: verdict)
            } else {
                sentenceAndFigure(ledger: ledger, verdict: verdict)
            }

            if context.crop.type != .sawit {
                receipt(ledger)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// One status, one number, one action. The rest of the dashboard scrolls.
    private func palmLead(ledger: CropMonthLedger, verdict: CropVerdict) -> some View {
        let amount = payment?.amount ?? (verdict.isAtRisk && ledger.revenue > 0 ? ledger.revenue : ledger.net)
        let caption: String = {
            if let payment {
                let when = payment.saleDate.map { SekebunFormatters.day($0, relativeTo: context.asOf) } ?? "the last"
                return "unpaid from the \(when) sale"
            }
            return verdict.detail ?? netCaption(ledger)
        }()

        return VStack(spacing: 14) {
            VStack(spacing: 6) {
                SekebunMoneyText(
                    amount: amount,
                    font: SekebunTypography.metricHero,
                    markFont: SekebunTypography.body,
                    tint: payment != nil || verdict.isAtRisk
                        ? SekebunVisualLanguage.signal
                        : .primary
                )
                Text(caption)
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .animation(.smooth(duration: 0.22), value: amount)

            SekebunChip(
                title: context.crop.currentStage.displayName,
                systemImage: context.crop.type.symbolName,
                tint: SekebunVisualLanguage.accent
            )

            Text(palmMeta)
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let payment {
                Button {
                    onRecordPayment(payment)
                } label: {
                    Text("Mark paid")
                        .font(SekebunTypography.rowTitleStrong)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(SekebunVisualLanguage.signal, in: Capsule())
                }
                .buttonStyle(SekebunPressStyle())
                .accessibilityIdentifier("crop-mark-paid")
                .accessibilityHint("Records a payment against this unpaid sale after you confirm it")
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(SekebunFormatters.moneyExact(amount)). \(caption). \(context.crop.currentStage.displayName). \(palmMeta)."
        )
    }

    private var palmMeta: String {
        var parts: [String] = [context.crop.displayBlockLabel]
        if let area = context.crop.areaHa {
            parts.append(area.formatted(.number.precision(.fractionLength(0))) + " ha")
        }
        if let typical = context.cadence.typicalGapDays,
           let since = context.cadence.daysSinceLastRound
        {
            let remaining = typical - since
            if remaining > 0 {
                parts.append("next cycle \(remaining)d")
            } else {
                parts.append("cycle due")
            }
        }
        return parts.joined(separator: " · ")
    }

    private func sentenceAndFigure(ledger: CropMonthLedger, verdict: CropVerdict) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(verdict.headline)
                        .font(SekebunTypography.lead)
                        .foregroundStyle(verdict.isAtRisk ? SekebunVisualLanguage.signal : .primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if isHistoric {
                        SekebunChip(title: "Past", systemImage: "clock", tint: .secondary)
                    }
                }
                if let detail = verdict.detail {
                    Text(detail)
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                SekebunMoneyText(
                    amount: ledger.net,
                    font: SekebunTypography.metricHero,
                    markFont: SekebunTypography.body,
                    tint: ledger.net < 0 ? SekebunVisualLanguage.signal : .primary
                )
                Text(netCaption(ledger))
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
            }
            .animation(.smooth(duration: 0.22), value: ledger.net)
        }
    }

    private func receipt(_ ledger: CropMonthLedger) -> some View {
        VStack(spacing: 0) {
            SekebunRule()
            ReceiptRow(
                symbolName: ActivityType.sell.symbolName,
                label: "Sold",
                detail: ledger.harvestedKilograms > 0
                    ? SekebunFormatters.weight(kilograms: ledger.harvestedKilograms)
                    : nil,
                amount: ledger.revenue,
                isCommitted: false
            )
            SekebunRule()
            ReceiptRow(
                symbolName: ActivityType.buyInput.symbolName,
                label: "Field costs",
                detail: ledger.costPerKilogram.map { "\(SekebunFormatters.money($0))/kg" },
                amount: -ledger.recordedCosts,
                isCommitted: false
            )
            if let commitment = ledger.commitment {
                SekebunRule()
                ReceiptRow(
                    symbolName: commitment.symbolName,
                    label: commitment.label,
                    detail: commitmentBasis(commitment),
                    amount: commitment.amount.map { -$0 },
                    isCommitted: true
                )
            }
            SekebunRule()
        }
    }

    private func netCaption(_ ledger: CropMonthLedger) -> String {
        if let commitment = ledger.commitment, commitment.amount != nil {
            return "net once the \(commitment.label.lowercased()) is paid"
        }
        return "net recorded this month"
    }

    /// A commitment always says where its figure came from, or that it has none.
    private func commitmentBasis(_ commitment: CropCommitment) -> String {
        guard let basisDate = commitment.basisDate else { return "amount not recorded" }
        return "est. from the round on " + SekebunFormatters.day(basisDate, relativeTo: context.asOf)
    }
}

/// One line of the receipt. Recorded money carries the confirmed seal; money that is
/// merely owed carries the dashed mark the app already uses for "needs a decision", so
/// the two never read as the same kind of fact.
struct ReceiptRow: View {
    let symbolName: String
    let label: String
    let detail: String?
    let amount: Int?
    let isCommitted: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isCommitted ? "circle.dashed" : "checkmark.seal.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isCommitted ? Color.secondary : SekebunVisualLanguage.accent)
                .frame(width: 14)
                .accessibilityHidden(true)

            Image(systemName: symbolName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .accessibilityHidden(true)

            Text(label)
                .font(SekebunTypography.rowTitle)
                .lineLimit(1)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                if let amount {
                    SekebunMoneyText(
                        amount: amount,
                        font: SekebunTypography.metricCompact,
                        markFont: SekebunTypography.provenance
                    )
                } else {
                    Text("—")
                        .font(SekebunTypography.metricCompact)
                        .foregroundStyle(.secondary)
                }
                if let detail {
                    Text(detail)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(isCommitted ? "Due" : "Recorded"). \(label). "
                + (amount.map(SekebunFormatters.moneyExact) ?? "amount not recorded")
                + (detail.map { ". \($0)" } ?? "")
        )
    }
}
