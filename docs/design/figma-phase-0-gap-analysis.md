---
title: Figma phase 0 gap analysis
status: active
updated: 2026-08-09
---

# Figma phase 0 gap analysis

This document locks the product and design-system scope before any Figma canvas mutation. The target file is `Sekebun — Beta Product Design` (`DlAKYL9agSYsvDYJdCvbZa`). The owner reports that it is blank. Direct Figma file metadata and library inspection remain mandatory before creation; the current Codex task does not expose the connected Figma write/read tools, so no canvas work is claimed here.

## Phase 0 status

| Task | Status | Evidence |
| --- | --- | --- |
| P0.a Audit code, screenshots, and prototype | complete | SwiftUI capture, extraction, Inbox, Review, domain models, product docs, current screenshots, and local interactive prototype inspected |
| P0.b Inspect Figma file | waiting for connector surface | owner confirms blank file; plugin metadata is not exposed to this task |
| P0.c Inspect Apple/iOS libraries | partially complete | official iOS and iPadOS 27 UI kit identified; file subscription and component keys still require Figma inspection |
| P0.d Lock beta scope | complete | page, token, component, screen, and case scope below |
| P0.e Reconcile code and intended design | complete | contradiction register below |
| P0.f Publish gap analysis | complete | this document |

Figma writes must not begin until P0.b and P0.c are completed with the live connector.

## Product architecture lock

One evidence item enters once, becomes one proposal packet, and may create zero, one, or several confirmed outcomes.

```text
Capture or share
-> immutable source saved locally
-> immediate acknowledgement; owner may leave
-> asynchronous reading
-> one proposal packet
-> owner reviews only consequential uncertainty
-> atomic records or file only
-> exact receipt
-> visible farm/block impact
```

The source modality controls preservation and preview. It does not determine the business record.

```text
WhatsApp | receipt | invoice | photo | document | note | future voice
                                ↓
                       immutable evidence
                                ↓
                       proposal packet
                                ↓
 operation | finance | observation | document | task | file only
```

## Navigation lock

Use four native beta tabs:

1. Today
2. Farms
3. Inbox
4. Search

Capture is a global `+` action or native tab-bar accessory, not a fifth destination. Chat is removed from the primary beta navigation because Sekebun is an evidence-backed operating memory, not a chatbot shell.

When only one farm exists, hide persistent farm switching. When multiple farms exist, use a compact toolbar menu while preserving strict farm ownership in the model.

## Figma page scope

1. `00 — Product + Flow Map`
2. `01 — Foundations`
3. `02 — Components`
4. `03 — Capture`
5. `04 — Inbox`
6. `05 — Review`
7. `06 — Destination + Zoning`
8. `07 — Confirmation + Farm Impact`
9. `08 — Setup + Module Customization`
10. `09 — Search + Provenance`
11. `10 — Prototype Cases`
12. `99 — Archive / Anti-reference`

The archive contains the current extraction-theatre and four-crop screenshots only as labelled evidence of what is being replaced.

## Foundation scope

### Variable collections

- `Primitive`: neutral, green, copper, red, and white/black values; single value mode; hidden scopes.
- `Color`: light and dark semantic modes for canvas, content surface, raised surface, primary/secondary/tertiary label, separator, action, exception, danger, success, focus, and glass edge.
- `Space`: 4, 8, 12, 16, 20, 24, 32.
- `Radius`: 12, 16, 22, 28, and full.
- `Size`: 44-point minimum control, iPhone content widths, hairline divider.

### Text styles

Use SF Pro and Dynamic Type equivalents: Large Title, Title 1, Title 2, Headline, Body, Callout, Subheadline, Footnote, Caption 1, Caption 2, plus monospaced-digit metric variants. Do not substitute Inter.

### Effects

- Control glass: regular and prominent.
- Scrolled-under separation.
- Reduced-transparency opaque fallback.
- Increased-contrast edge.
- Focus ring.

Liquid Glass is the functional navigation and control layer. Evidence, proposals, financial records, and farm records remain opaque content underneath it.

## Component scope

Build components in dependency order:

1. `EvidenceKindGlyph`
2. `LifecycleState`
3. `FieldOriginLabel`
4. `CaptureAction`
5. `AttachmentThumbnail`
6. `MetricEquation`
7. `EvidenceComposer`
8. `CaptureContext`
9. `IntakeAcknowledgement`
10. `EvidenceRow`
11. `SourceStrip`
12. `ProposalHeadline`
13. `NeedsInputRow`
14. `DestinationBreadcrumb`
15. `FarmAreaRow`
16. `OutcomeRow`
17. `FieldOriginRow`
18. `DetailsDisclosure`
19. `StickyConfirmationBar`
20. `ConfirmationReceipt`
21. `InsightRow`

Each consequential component needs default, pressed, disabled, loading, offline, error, reduced-transparency, and increased-contrast coverage where relevant. Reuse official iOS 27 chrome and SF Symbols when the live file exposes the Apple library.

## Screen and prototype scope

The main clickable task is:

`WhatsApp palm sale -> source safe -> Inbox -> sale review -> Block D -> sale + receivable -> exact receipt -> highlighted farm ledger update -> original evidence`

Also prototype complete branches for:

- harvest plus sale, with an outcome removed before atomic confirmation;
- fertilizer receipt to block, farm-wide, or file only;
- durian photo to observation without diagnosis;
- letter to file only with optional reminder;
- duplicate comparison;
- offline capture and visible retry;
- failed extraction and manual filing;
- no farm and unassigned filing;
- cross-farm mismatch and blocked confirmation.

Descriptive cards are not sufficient. Every recovery case needs controls, resulting state, and truthful receipt.

## Modality truth table

| Source | Likely outcomes | Never assume |
| --- | --- | --- |
| WhatsApp screenshot/text | operation, finance, observation, task, file | independently verified truth |
| Receipt | purchase, expense, document | material was applied |
| Invoice | payable, receivable, document, reminder | invoice was paid |
| Payment screenshot | payment or proposed match | which record it settles |
| Field photo plus note | observation, site check, task | agronomy diagnosis |
| Field photo without note | evidence only or owner-added observation | disease, treatment, or performed work |
| Letter/agreement | document and optional task | activity occurred |
| Owner note | observation, task, decision, reported operation | external verification |
| Voice, later | transcript and any outcome above | transcript accuracy or disposable source audio |

## Customization contract

Customization is constrained, not arbitrary:

| Layer | Owner controls | Sekebun controls |
| --- | --- | --- |
| Structure | farm and area names/facts | stable IDs and ownership rules |
| Vocabulary | owner terms such as `Blok D` or `Kebun Lama` | normalized crop and unit semantics |
| Attention | two priorities such as work, yield, cash, payment, freshness | evidence rules and deterministic resurfacing |
| Presentation | keep, hide, and reorder curated modules | available module library |

Setup asks only for farm, crops, first useful management areas, and two priorities. Sekebun proposes three modules. The owner keeps, hides, or reorders them. AI does not invent arbitrary dashboard layouts.

## Code-to-design contradictions

| Current implementation | Target contract |
| --- | --- |
| Capture chooses `farms.first` | source can remain unassigned; no silent destination |
| Share import chooses first farm | queue/import evidence before routing |
| Capture is nondismissible during processing | source saved first; owner may leave immediately |
| Fixed five-stage extraction theatre | one passive item-level status |
| Failed live extraction silently becomes deterministic output | explicit failure, retry, manual review, or file only |
| One source can become several unrelated Inbox drafts | one proposal packet appears once |
| Confirmation creates exactly one `Activity` | zero-or-many atomic outcome records |
| Generic seven-field Form | statement first; details on demand |
| Sale rows hide quantity when total exists | show quantity × unit price = total together |
| Palm titles are hard-coded | derive crop and business meaning from confirmed context |
| Coffee and rice remain in active demo paths | palm first, durian second; legacy enums only |
| Chat is a primary tab | Search replaces Chat for beta retrieval |
| Client API key UI remains | controlled backend before external beta |

## Acceptance criteria

- One evidence item appears once through capture, Inbox, review, and confirmation.
- Capture never waits on the model before the owner may leave.
- Routine palm-sale review shows quantity, unit price, total, payment state, destination, and durable outcomes in one screen.
- Sale does not imply harvest.
- Payment state belongs to a financial record; it is not counted as a record by itself.
- Source evidence is provenance and is not counted as an outcome.
- File only creates no operation or farm metric.
- Removing an outcome updates the confirmation count and receipt.
- No unresolved or cross-farm destination can update metrics.
- Confirmation demonstrates the correct farm/block update and source link.
- Every recovery branch is clickable.
- Components use variables and variants instead of copied frames.
- All targets are at least 44 points.
- Light/dark, large Dynamic Type, VoiceOver order, Reduce Motion, reduced transparency, increased contrast, and grayscale are represented.

