---
title: Sekebun beta Figma prototype brief
status: locked-for-prototyping
updated: 2026-08-09
---

# Sekebun beta Figma prototype

## Working artifact

- Interactive, import-ready prototype: `docs/prototypes/sekebun-evidence-flow/index.html`
- Styles and design tokens: `docs/prototypes/sekebun-evidence-flow/styles.css`
- Prototype interactions: `docs/prototypes/sekebun-evidence-flow/app.js`
- Rendered review evidence: `.impeccable/review/`
- Apple visual source: [iOS and iPadOS 27 UI Kit](https://www.figma.com/community/file/1651309003795292092/ios-and-ipados-27)

The local artifact is the visual and interaction source for the Figma build. It keeps progress inspectable when the external Figma connector is unavailable and prevents a later canvas session from reinterpreting the locked flow.

## Outcome

Prototype a calm, native iPhone workflow in which a busy farm owner can drop evidence into Sekebun, leave immediately, and later approve one intelligible statement. The prototype replaces the current blocking extraction theatre and generic activity form with asynchronous intake, explicit routing, exception-led review, atomic confirmation, and a precise save receipt.

This is a product-flow prototype, not a cosmetic reskin of the current SwiftUI screens.

## Product frame

- Primary crop: oil palm.
- Secondary crop: durian.
- Primary user: one smallholder owner who may inspect the app only a few times each month.
- Primary job: centralize scattered operational evidence and turn it into trustworthy records and useful follow-up.
- Source modalities: WhatsApp screenshot or text, photo, receipt, invoice, letter/document, owner note, and future voice.
- Visual direction: an iOS 27 Liquid Glass operating ledger. Keep the expressive, dark, edge-to-edge identity of the existing Sekebun prototype while replacing its cluttered extraction theatre. Use Notion's density and durable-information lesson without copying its web interface.
- Platform: design against Apple's iOS 27 Figma UI kit and implement through native iOS 26+ SwiftUI Liquid Glass APIs so the app automatically inherits the refined 2027 appearance. Preserve Dynamic Type, VoiceOver, Reduce Motion, increased contrast, reduced transparency, and light/dark appearance.

## Experience principles

1. Rich underneath, sparse by default.
2. Preserve the source before interpreting it.
3. Statement first, schema second.
4. Show exceptions and consequences, not every editable field.
5. Source, suggestion, destination, and saved records remain visibly distinct.
6. Unresolved is safer than silently wrong.
7. Processing is passive; warnings interrupt only when a decision is unsafe.
8. Confirmation is atomic, precise, and recoverable.
9. Density comes from alignment and typography, not nested cards.
10. Crop specificity comes from information and owner vocabulary, not crop-colored chrome.

## Figma file structure

### `00 — Product + Flow Map`

- Product promise and user context.
- Current anti-flow: capture -> blocking theatre -> generic form -> unclear destination.
- Target flow: capture/share -> source safe -> asynchronous reading -> review exceptions -> confirm/file -> exact receipt.
- Trust chain: evidence -> proposal packet -> confirmed record(s) -> insight/task.
- Prototype branch map and beta boundary.

### `01 — Foundations`

- iPhone frame and safe-area rules.
- Semantic light and dark colors.
- SF Pro text styles using Dynamic Type equivalents.
- Spacing, corner radius, divider, and minimum 44-point target tokens.
- SF Symbols inventory.
- Status semantics: waiting, ready, needs input, duplicate, failed, saved, filed only.
- Field-origin semantics: source, owner context, suggested, calculated, user supplied, missing.

Use palm green as the primary interactive tint and copper only for genuine operational exceptions or durian context. Status must never rely on color alone.

Liquid Glass belongs to the floating control and navigation layer: tab bars, toolbars, focused sheets, primary actions, compact context controls, and transitions. Evidence, proposals, and farm records remain a readable content layer beneath it. Do not apply decorative glass to every row or card.

### `02 — Components`

- `ScreenChrome`
- `EvidenceComposer`
- `AttachmentThumbnail`
- `CaptureAction`
- `CaptureContextRow`
- `CompactProcessingStatus`
- `EvidenceRow`
- `EvidenceKindGlyph`
- `MetricEquation`
- `DestinationCaption`
- `LifecycleStatus`
- `SourceStrip`
- `ProposalHeadline`
- `DestinationBreadcrumb`
- `NeedsInputRow`
- `OutcomeToggleRow`
- `FieldOriginLabel`
- `DetailsDisclosure`
- `StickyConfirmationBar`
- `ConfirmationReceipt`
- native button, menu, disclosure, picker, empty, loading, disabled, and error states.

Avoid a generic card component. Use compact operational content surfaces plus native glass controls; contained surfaces must carry evidence, records, or a decision—not decoration.

### `03 — Capture`

- Global `Add to Sekebun` sheet.
- Capture opened from an oil-palm block with inherited owner context.
- WhatsApp screenshot attached.
- Receipt/document attached.
- Source safely added and sheet dismissed.
- Fast completion variant with `Review now`.
- Offline variant: `Saved on this iPhone · Waiting for connection`.

### `04 — Inbox`

- Needs review, Processing, and Recent sections.
- Palm sale row with the full operational equation.
- Fertilizer receipt needing a destination.
- Durian observation.
- Filed letter.
- Duplicate, offline, failed, and empty states.
- Search/filter state without permanently expanding a confirmed-items section.

### `05 — Review`

- Palm sale with operation and finance outputs.
- Palm harvest plus sale in one proposal packet.
- Fertilizer receipt with unresolved destination.
- Durian photo observation.
- Letter with filed-only and optional reminder.
- Full source viewer.
- Details disclosure with field origins and source anchors.
- Destination picker.

### `06 — Destination + Zoning`

- Farm-to-area hierarchy with stable area identity.
- Oil-palm block rows with hectares, planting year/age, and productive state.
- Durian area rows with hectares/tree count, age band, and lifecycle stage.
- Farm-wide, choose-later, no-farm, and cross-farm-blocked states.
- Add-block nested sheet.

### `07 — Confirmation + Farm Impact`

- Exact receipt for one record.
- Exact receipt for two atomic records.
- Filed-only receipt.
- Undo snackbar.
- `View Block D`, `Review next`, and `Done` paths.
- Newly saved ledger row highlighted in Block D.
- Metric-to-record-to-original-source provenance path.

### `08 — Setup + Module Customization`

- Farm name and location.
- Oil palm, durian, or both.
- First useful management areas only.
- Two owner priorities: work, yield, cash, payment, or freshness.
- Three proposed modules with keep, hide, and reorder controls.
- No arbitrary AI-generated dashboard layout.

### `09 — Search + Provenance`

- Search across evidence, confirmed records, documents, people, and dates.
- Result type and reason for match.
- Source evidence, confirmed record, and derived insight remain visibly distinct.
- Metric to contributing records to exact source.

### `10 — Prototype Cases`

- Main clickable palm-sale journey.
- Fertilizer ambiguity branch.
- Durian observation branch.
- Filed-only branch.
- Duplicate comparison branch.
- Offline/failure and manual-file branch.

### `99 — Archive`

- Screens or experiments intentionally removed from the active prototype.
- Existing green/orange dashboard and extraction-theatre screenshots as labelled anti-reference only.

## Main clickable journey

1. Open `Add to Sekebun`.
2. Attach a WhatsApp screenshot and optionally add context.
3. Tap `Add to Inbox`.
4. See truthful acknowledgement and close freely.
5. Open the ready inbox item.
6. Read: `Sold 1,850 kg of oil-palm fruit for Rp4,347,500. Payment has not arrived.`
7. Confirm or correct `Kebun Keluarga › Oil palm › Block D`.
8. Review included outputs: sale and outstanding payment state, with original evidence attached.
9. Tap `Confirm 2 records`.
10. See the exact save receipt and open Block D.

The two records are a sale operation and a receivable carrying an outstanding payment state. A sale does not prove harvesting occurred. Source evidence is provenance and is not counted as an outcome.

## Screen contracts

### Capture sheet

1. Navigation: `Cancel` and `Add to Inbox`.
2. Composer: `Describe what happened…`.
3. Attachment preview strip.
4. Actions: Camera, Photos, Scan Document, Files, Voice as a designed future state.
5. Compact context: resolved destination or `Choose later`.
6. Inline processing or error status.

Store the source before network work. Never force the owner to remain while extraction runs.

### Inbox row

1. Source thumbnail or glyph.
2. Plain suggestion.
3. Useful fact or equation.
4. Destination or `Unassigned`.
5. Lifecycle state and age.

Palm example:

```text
Palm sale · Payment outstanding
1,850 kg × Rp2,350/kg = Rp4,347,500
Kebun Keluarga · Block D · 8 min ago
```

### Review

1. Source strip.
2. Plain-language proposal headline.
3. Destination breadcrumb.
4. `Needs you` only for blockers or consequential uncertainty.
5. Included durable outcomes.
6. Review-details disclosure.
7. Sticky confirmation action.

Do not show confidence percentages. Show uncertainty only when it changes a decision. Do not label a sale as a harvest unless the source explicitly says harvesting occurred. Do not count `Payment status` as a record; it belongs to a financial record such as a receivable. Do not count original evidence as an outcome.

### Destination picker

```text
Farm
└── Crop context
    ├── Specific block or zone
    ├── Farm-wide / Not applicable
    └── Unresolved
```

- A farm change filters eligible areas immediately.
- Never choose the first persisted farm, crop, or block silently.
- `Farm-wide` is intentional, not missing.
- `Unresolved` may be filed but cannot update consequential metrics.
- Allow `Add a block or zone…` without inventing one.

### Confirmation receipt

```text
Saved to Kebun Keluarga · Block D

Sale operation        1,850 kg at Rp2,350/kg
Receivable            Rp4,347,500 · Outstanding
Source                WhatsApp screenshot

View Block D          Done
```

The result must name every saved outcome and destination. Provide recoverable undo and never bulk-confirm unrelated evidence.

## Prototype case matrix

| Case | Proposal | Decision to prototype | Result |
|---|---|---|---|
| Palm WhatsApp sale | Sale, quantity, unit price, gross, unpaid | Confirm block and payment state | Sale with outstanding payment |
| Palm harvest and sale | Harvest operation plus sale | Keep/remove outcomes; confirm destination | Two atomic records |
| Fertilizer receipt | Purchase/expense only | Choose specific area, farm-wide, or file | Expense; no invented application |
| Durian photo with note | Observation | Confirm area and wording | Observation linked to photo |
| Durian photo without note | No clear activity | Add memory or file only | No fabricated diagnosis |
| Letter/agreement | Document and optional due-date task | File and optionally add reminder | Filed-only or document plus task |
| Exact duplicate | Earlier evidence match | View earlier or keep another copy | No duplicate record by default |
| Offline capture | Queued source | Close or file manually | Durable evidence, visible retry |
| Model refusal/incomplete | Manual review | Retry, add details, or file | No fake successful extraction |
| No farm | Unassigned | Add destination later or file generally | Discoverable evidence |
| Cross-farm mismatch | Blocking warning | Correct destination | Confirmation remains blocked |

## Evidence semantics to communicate

- A receipt proves a purchase or claim; it does not prove material was applied.
- An invoice proves an amount requested; it does not prove payment.
- A WhatsApp report is a reported operation, not independent physical verification.
- A field photo supports an observation; it does not create an agronomy diagnosis.
- A payment screenshot may propose a match but cannot silently settle a sale.
- A letter may be useful knowledge without becoming an activity.
- Missing and intentionally farm-wide are different states.

## Zoning and customizability

- Preserve the owner's area names, such as `Blok D`, `Kebun Lama`, or `Sisi Jalan`.
- Do not require complete zoning before first capture. Ask when routing ambiguity first matters.
- Prototype stable areas with crop, area hectares, planting year or approximate age, and productive state.
- Oil-palm yield, harvest cadence, fertilizer, cost, and productive-area metrics use stable areas.
- Durian uses the same area identity in beta; individual-tree management is deferred.
- Dashboard customization is a curated module library: cash, yield, work completion, payment, and evidence freshness. Allow show, hide, and reorder; do not prototype arbitrary generated dashboards.

## Beta boundary

Prototype and build:

- text, screenshot/photo, and one receipt/document;
- asynchronous durable intake;
- palm sale and harvest;
- fertilizer purchase with ambiguous destination;
- durian observation;
- filed-only document;
- explicit farm and block routing;
- operation plus finance packet;
- offline, failed, duplicate, retry, and exact confirmation receipt.

Design as future state but defer implementation:

- voice recording and transcription;
- multiple attachments;
- detailed source anchors and correction history;
- split destinations inside one proposal packet.

Exclude from beta:

- rice and coffee;
- arbitrary dashboard generation;
- full accounting and inventory;
- individual durian-tree records;
- multi-user permissions;
- automated agronomy diagnosis;
- bulk confirmation;
- client-side provider keys.

## Acceptance checklist

- The primary palm journey is clickable from capture to saved destination.
- The owner can leave while extraction is running.
- Every input remains visible after offline or failed extraction.
- Review prioritizes one plain statement and unresolved decisions.
- Palm sale shows quantity, unit price, total, and payment state together.
- Farm, crop context, and area are explicit before consequential save.
- The receipt names all saved records and their exact destination.
- Filed-only creates no fake operation.
- Duplicate and cross-farm states prevent accidental records.
- Light/dark, large text, grayscale, and 44-point target checks pass.
- No extraction theatre, crop-color card system, generic seven-field form, or hidden deterministic fallback appears in the target design.
