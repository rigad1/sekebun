---
title: Sekebun current UI refinement and monthly review plan
date: 2026-08-12
artifact_contract: ce-unified-plan/v1
artifact_readiness: implementation-ready
execution: code
product_contract_source: ce-plan-bootstrap
---

# Sekebun current UI refinement and monthly review plan

## Goal Capsule

Refine Sekebun's existing native identity instead of replacing it. Establish one semantic type hierarchy, make Farm metrics readable, turn Inbox into a decision-first queue, give Chat visible scope and provenance, and add a dynamic Monthly Review derived only from confirmed records.

---

## Product Contract

### Requirements

- R1. Preserve the current green farm identity, native navigation, charts, seasonal visuals, and material tab bar.
- R2. Operational information must use a stable semantic type hierarchy and remain legible with Dynamic Type.
- R3. Inbox must prioritize unresolved owner decisions over completed lifecycle history while preserving every Slice 4 state.
- R4. Chat must show active-farm scope, record freshness, answer origin, and supporting confirmed records without implying unsupported AI certainty.
- R5. Monthly Review must summarize one farm and month from confirmed activities, deterministic analytics, and RulesEngine output.
- R6. Monthly Review must remain a derived view. It must not persist a second copy of farm truth or invent missing observations.
- R7. No flow may select a farm implicitly. No report, Inbox row, or Chat answer may cross the active-farm boundary.

### Scope Boundaries

In scope: shared typography roles, Today and Farm type cleanup, adaptive Farm KPI layout, decision-first Inbox grouping and row hierarchy, Chat scope/provenance surfaces, and a navigable Monthly Review.

Deferred: PDF or CSV export, scheduled report delivery, persisted report snapshots, AI-generated agronomy claims, new backend work, broad light/dark redesign, and unrelated bug fixing.

---

## Planning Contract

- KTD1. Add a small `SekebunTypography` semantic namespace backed by Dynamic Type styles. Do not introduce fixed point sizes or custom fonts.
- KTD2. Keep Inbox lifecycle truth unchanged. Presentation combines pending and failed drafts into the active decision queue and visually demotes resolved states.
- KTD3. Keep Chat as a native conversation. Add source-shaped metadata to assistant messages and a material composer; do not add decorative AI gradients.
- KTD4. Compute Monthly Review on demand from `FarmAnalytics`, `RulesEngine`, and the active farm's confirmed activities. Treat current month as a live review with an explicit freshness timestamp.
- KTD5. Present Monthly Review through Today navigation rather than a fifth tab.

---

## Implementation Units

### U1. Establish semantic typography and readable Farm density

- **Files:** `Sekebun/Views/Components/SekebunTypography.swift`, `Sekebun/Views/Today/TodayView.swift`, `Sekebun/Views/Kebun/KebunView.swift`, `Sekebun/Views/Kebun/CropDetailView.swift`, `Sekebun/Views/Components/SeasonBandView.swift`.
- **Approach:** Apply stable roles for screen, section, row, value, supporting, provenance, and chart text. Replace the four-column oil-palm KPI row with an adaptive two-column grid.
- **Test scenarios:** Type roles use semantic fonts only; the season marker no longer uses an 8-point fixed font; four KPIs remain readable at accessibility sizes.

### U2. Make Inbox decision-first

- **Files:** `Sekebun/Views/Inbox/InboxView.swift`, `SekebunTests/TrustInvariantTests.swift` when presentation policy coverage is practical.
- **Approach:** Put pending and failed items under `Needs your decision`; retain Duplicate as a separate exception; move Saved and Filed into `Recently resolved`. Give each lifecycle state a distinct symbol, label, and restrained surface treatment while simplifying row metadata.
- **Test scenarios:** Every `DraftStatus` maps to the intended presentation group; discarded remains hidden; active-farm filtering and Review routing remain unchanged.

### U3. Give Chat native scope and provenance

- **Files:** `Sekebun/Views/Chat/ChatView.swift`, `Sekebun/Views/Chat/FarmChatContext.swift` if source projections need extension.
- **Approach:** Add a compact active-farm context strip, bring suggestion actions into the empty-state composition, use system material for the composer, and present assistant origin plus an expandable supporting-record summary.
- **Test scenarios:** No-farm state remains disabled; farm changes cancel and clear conversations; local, model, and failure origins remain distinguishable; provenance never names records outside the active farm.

### U4. Add dynamic Monthly Review

- **Files:** `Sekebun/Services/Analytics/FarmAnalytics.swift`, `Sekebun/Views/Reports/MonthlyReviewView.swift`, `Sekebun/Views/Today/TodayView.swift`, `SekebunTests/TrustInvariantTests.swift`.
- **Approach:** Add a pure monthly summary projection with cashflow, crop performance, activity counts, unpaid receivables, evidence coverage, and attention items. Navigate from Today and Cashflow into a readable review whose claims expose period and source counts.
- **Test scenarios:** Only confirmed active-farm activities contribute; transfers and observations do not double-count money; month boundaries use the Jakarta calendar; empty months render honestly; unpaid and attention totals match deterministic rules.

---

## Verification Contract

- Run focused unit tests for new monthly summary and Inbox presentation policy.
- Run `xcodegen generate` because a new source file and view are added.
- Run a generic iOS Simulator build without launching Simulator.
- Run `git diff --check`.
- Defer broad simulator and UI-test execution unless compilation or focused checks expose a risk.

---

## Definition of Done

- The current Sekebun visual identity remains recognizable.
- Meaningful operational text no longer uses `caption2` or fixed 8-point type.
- Farm KPIs, Inbox states, and Chat provenance have distinct readable hierarchy.
- Monthly Review is reachable from Today and derives only from active-farm confirmed records.
- No new persisted truth, migration, backend, export, or fifth-tab scope is introduced.
- No unrelated user changes are overwritten, staged, committed, or pushed.
