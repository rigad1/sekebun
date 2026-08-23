---
title: Sekebun beta foundation implementation plan
date: 2026-08-09
artifact_readiness: implementation-ready
product_contract_source: docs/brainstorms/2026-08-09-beta-foundation-requirements.md
status: ready
product_contract_preservation: unchanged
---

# Sekebun beta foundation implementation plan

## Outcome

Deliver a sequence of independently testable vertical slices that turns the current four-crop prototype into a trustworthy oil-palm-first/durian-second TestFlight without destroying legacy local data.

## Slice 1 — Farm routing integrity (P0)

Progress on 2026-08-09: the trusted model now rejects a crop owned by another farm, the review picker filters crops by the selected farm and clears invalid cross-farm selection, and an 11-test trust suite passes. Explicit active-farm state, query scoping, and share-import routing remain.

### Behavior

- Introduce explicit active-farm selection/state.
- Scope capture, share import, Today, Farm, Inbox destinations, and crop pickers to that farm.
- Enforce crop/farm ownership inside confirmation.
- Keep unassigned evidence when no farm exists.

### Likely files

- `Sekebun/Models/DomainModels.swift`
- `Sekebun/Services/SharedInboxImporter.swift`
- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Review/ReviewProposalView.swift`
- `Sekebun/Views/Today/TodayView.swift`
- `Sekebun/Views/Kebun/KebunView.swift`
- `SekebunTests/TrustInvariantTests.swift`

### Acceptance

- AE1 passes with two farms.
- Share/capture never infer destination from fetch order.
- Cross-farm confirmation fails with a clear model error.
- Dashboard queries cannot mix farms.

## Slice 2 — Oil palm and durian active scope

### Behavior

- Add a supported-beta crop filter with oil palm first.
- Remove coffee/rice from visible cards, season bands, capture aliases, demo sample, rules, and normal seed path.
- Replace the coffee sample with a palm sale and a durian observation fixture.
- Preserve legacy enum cases for store compatibility.

### Likely files

- `Sekebun/Models/DomainModels.swift`
- `Sekebun/Services/SeedData.swift`
- `Sekebun/Services/FixturesCP1.swift`
- `Sekebun/Services/ExtractionService.swift`
- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Components/SeasonBandView.swift`
- `Sekebun/Views/Kebun/CropPresentation.swift`
- tests and preview fixtures

### Acceptance

- AE6 passes.
- New installs show oil palm and durian only.
- An existing store containing legacy crops opens without a decode/migration crash.

## Slice 3 — Calm review and correct metrics

### Behavior

- Replace the five-stage extraction theatre with a brief source-kind processing state.
- Redesign Inbox rows and Review around source, proposal, destination, and outcomes.
- Show `quantity × price = total` and payment state together.
- Derive titles from actual crop/context.

### Likely files

- `Sekebun/Views/Capture/ExtractionTheaterView.swift`
- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Inbox/InboxView.swift`
- `Sekebun/Views/Review/ReviewProposalView.swift`
- formatters, snapshots, and UI tests

### Acceptance

- AE2 passes in normal and large Dynamic Type.
- Reduce Motion removes nonessential transitions.
- Source evidence remains one tap away.

## Slice 4 — Evidence lifecycle and filed-only outcome

### Behavior

- Enrich evidence kind/metadata and add visible ingestion state.
- Persist versioned proposal metadata and field provenance.
- Add filed-only confirmation without fabricating an activity.
- Add visible retry/duplicate handling.

### Likely files

- `Sekebun/Models/DomainModels.swift`
- a new versioned schema/migration plan
- `Shared/ShareInboxStore.swift`
- `Sekebun/Services/SharedInboxImporter.swift`
- `Sekebun/Services/ExtractionService.swift`
- Inbox/review views and tests

### Acceptance

- AE3, AE4, and AE5 pass after restart and offline simulation.
- Source survives every failure path.

## Slice 5 — Stable oil-palm blocks and onboarding

### Behavior

- Add `FarmBlock` with farm ownership, area, planting year/age, and productive state.
- Add minimal owner onboarding and block editing.
- Route new records to optional stable block IDs.
- Keep a documented compatibility path for `Crop.blockLabel`.

### Acceptance

- Two oil-palm age zones can be distinguished and aggregated without text-label identity.
- Migration and rollback/recovery are tested with a V1 store fixture.

## Slice 6 — Evidence-linked resurfacing

### Behavior

- Implement only a few deterministic, explainable rules: harvest/yield cadence, fertilizer freshness, pruning/site check, and unpaid/receivable.
- Each item includes reason, freshness, source record IDs, and close/recompute behavior.

### Acceptance

- No insight appears from absent evidence as a healthy/confirmed fact.
- New confirmed evidence recomputes the relevant insight.

## Slice 7 — External TestFlight safety

### Behavior

- Add a controlled backend for AI calls and beta authentication/rate limits.
- Remove external-beta dependence on user-entered provider keys.
- Separate demo fixtures from real onboarding.
- Complete archive, signing, privacy, crash, offline, and TestFlight checks.

### Acceptance

- No provider secret is recoverable from the distributed app/config.
- Release checklist has exact executed evidence and a go/no-go decision.

## Verification strategy

- Model tests: ownership, idempotency, filed-only, duplicate, migration.
- Service tests: share queue import/retry/failure and strict extraction envelopes.
- UI tests: capture/review/success destination, large text, dark/light, offline state.
- Manual simulator/device: share extension, restart persistence, low network, screenshots.
- Release: audit script, debug/release builds, archive/signing, privacy manifest review.

## Risks and controls

- **Migration loss:** keep V1 compatibility and test from a copied store fixture.
- **Scope explosion:** each slice has its own acceptance boundary; no widget system before trust slices.
- **Synthetic confidence:** explicit demo mode; real empty/onboarding tests.
- **Agent conflicts:** one writer; reviewers read a stable diff.
- **Unsafe farm advice:** rules explain evidence and timing, not unverified agronomy prescriptions.

## First action

Continue Slice 1 with explicit active-farm state and farm-scoped queries/import. The model-level cross-farm guard is complete, but fetch-order routing is not.
