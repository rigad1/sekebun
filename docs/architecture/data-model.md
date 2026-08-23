---
title: Domain data model
status: target
updated: 2026-08-09
---

# Domain data model

## Ownership hierarchy

```text
Farm
└── FarmBlock (stable identity, area, planting year/age, crop type, productive state)
    └── confirmed records and linked evidence
```

Oil-palm blocks can have different ages and production states. For TestFlight, one block represents one useful management zone. A future `PlantingUnit` may represent mixed cohorts inside a block only if real evidence requires it.

## Core invariants

- Every `FarmBlock.farmID` resolves to an existing farm.
- Every confirmed record has a farm.
- An optional block must belong to that farm.
- An optional crop context must belong to that farm/block.
- Every confirmed record links to at least one source evidence item or has an explicit manual-source audit event.
- Source evidence bytes/text never change after capture.
- Derived insights contain source record IDs and can be recomputed.
- Monetary values store currency and distinguish forecast, invoiced, actual, paid, and outstanding.

## Transition from the current schema

The current `CropType` contains persisted rice and coffee values and the app uses `SekebunSchemaV1` without a migration plan. Do not delete legacy cases immediately.

### Beta-now

- Filter active creation and UI to oil palm and durian.
- Add explicit active-farm routing and enforce crop/farm consistency.
- Add visible evidence delivery/review/filed states.
- Add field provenance in a versioned proposal envelope or durable JSON blob.
- Keep current `Activity` shape stable while adding filed-only behavior.

### Next schema version

- Add `FarmBlock` with stable IDs.
- Add `FinancialRecord` and `TaskDecision`.
- Add an explicit SwiftData migration plan and migration tests.
- Backfill synthetic `Crop.blockLabel` values deterministically.

### Later, only from beta evidence

- Multiple attachments and pages.
- People/counterparties as stable entities.
- Planting units beneath blocks.
- Voice transcription.

## Oil-palm block fields for beta

- stable ID and farm ID;
- name/code;
- area in hectares;
- planting year or approximate age;
- productive, immature, replanting, or inactive state;
- crop type fixed to oil palm;
- optional owner notes;
- evidence freshness.

Yield, cost, and revenue comparison must aggregate by block and period from confirmed records. Never compare free-text labels as identity.
