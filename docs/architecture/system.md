---
title: System architecture
status: current-and-target
updated: 2026-08-09
---

# System architecture

## Current system

Sekebun is a SwiftUI iOS app with SwiftData persistence and an iOS share extension. The current trust spine is:

`SourceEvidence -> ExtractionDraft -> Activity`

Source evidence is retained, the draft is reviewable, and confirmation is idempotent. This is the correct foundation to evolve.

## Current gaps

- Capture and share import select the first farm.
- Dashboard and Farm surfaces are not consistently scoped to one active farm.
- Confirmation does not enforce crop/farm ownership.
- Share import has no durable visible retry/delivery state.
- All accepted outcomes become an `Activity`.
- Blocks are crop-owned text labels rather than stable farm entities.
- Live provider calls are made from the app with a client-stored key.

## Target beta boundaries

```mermaid
flowchart TB
    C["Capture sheet"] --> Q["Durable local intake queue"]
    S["Share extension"] --> Q
    Q --> E["Immutable source evidence"]
    E --> X["Extraction service boundary"]
    X --> P["Versioned proposal"]
    P --> H["Owner review"]
    H --> T["Atomic confirmation transaction"]
    T --> O["Operational record"]
    T --> F["Financial record"]
    T --> K["Filed knowledge or observation"]
    T --> A["Task or decision"]
    O --> I["Derived insight"]
    F --> I
    K --> I
    A --> I
```

## Trust boundaries

- The share queue and original evidence must survive extraction failure.
- Model output is untrusted data and must conform to a versioned strict schema.
- Candidate identifiers come from the app/service; the model may not invent IDs.
- Money totals and unit conversions are recomputed in trusted code.
- Confirmation validates farm/block/crop ownership and commits all outputs together.
- Dashboards and insights read confirmed records, never raw proposals.
- External AI requests go through a controlled backend for invited testers.

## Active farm scope

All user-facing queries should have explicit farm scope. A selected block must belong to that farm. A crop context must belong to the farm or block. “First row in storage” is not a product decision and must never be used as routing behavior.

## Demo separation

Synthetic fixtures should run only in an explicit demo/preview/test configuration. A real beta owner should see onboarding or their persisted farm, not an automatically mutated four-crop farm.
