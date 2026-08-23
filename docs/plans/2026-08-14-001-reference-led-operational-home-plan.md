---
title: Sekebun reference-led operational home redesign
date: 2026-08-14
artifact_contract: ce-unified-plan/v1
artifact_readiness: implementation-ready
execution: code
product_contract_source: user-supplied-visual-reference
---

# Sekebun reference-led operational home redesign

## Goal Capsule

Translate the supplied delivery-dashboard reference into Sekebun's evidence-first operating context. Preserve native iPhone behavior and every farm-routing, provenance, confirmation, and persistence contract while giving the app a brighter, more decisive hierarchy: one dominant green operational state, compact actions, quiet grouped evidence, and consistent soft surfaces.

## Product Contract

### Requirements

- R1. Treat the reference as visual direction only. Do not copy logistics content, map metaphors, people, or claims into Sekebun.
- R2. Today must answer three owner questions in order: what needs attention, what can I do now, and what confirmed evidence changed recently.
- R3. The dominant green region must present confirmed or deterministically derived farm state, with visible freshness and provenance language.
- R4. Capture, Inbox, Farm, Monthly Review, and Chat keep their current routing and trust boundaries. No action silently selects a farm or confirms a proposal.
- R5. Use native SwiftUI navigation, semantic system colors, Dynamic Type, VoiceOver, Reduce Motion, light/dark appearances, and 44-point targets.
- R6. Active beta crop presentation remains oil-palm-first and durian-second. Legacy rice and coffee values remain persistence-compatible but do not re-enter active UI.
- R7. Preserve all unrelated local changes. Do not stage, commit, push, reset, or rewrite persistence.

### Scope Boundaries

In scope: shared visual tokens and surface components; Today composition; contextual shell tint/capture emphasis; Farm card surface alignment; UI identifiers needed for verification; simulator screenshots; signed device install and launch.

Out of scope: model or fixture semantics, new analytics, new evidence states, custom tab-bar replacement, backend work, migration work, destructive fixture replacement, or changes to capture/review confirmation logic.

## Direction Contract

- THESIS: A single operational pulse leads; the rest of the screen explains the next safe actions and their evidence.
- OWN-WORLD: bright semantic canvas, committed Sekebun green, deep ink action contrast, 22-26 point continuous corners, thin separators, soft offset depth, and system typography.
- STORY: orient to the active farm, act on the most consequential item, capture or inspect evidence, then scan recent confirmed records.
- FIRST VIEWPORT: greeting and farm identity, a large green priority card, then four compact actions; the system tab bar remains native.
- FORM: reference-led native operational dashboard; the supplied image is the visual authority, translated rather than copied.

## Implementation Units

### U1. Establish visual primitives

- **Files:** `Sekebun/Views/Components/SekebunVisualLanguage.swift`, `project.yml` or generated project when required.
- **Approach:** Add semantic adaptive colors, spacing, corner, shadow, surface, status-pill, and action-tile primitives without introducing custom fonts or global mutable theme state.
- **Verification:** Compile in light and dark appearance; inspect Dynamic Type behavior; confirm no raw logistics content or private assets.

### U2. Recompose Today around operational priority

- **Files:** `Sekebun/Views/Today/TodayView.swift`.
- **Approach:** Replace the low-salience header with farm identity; turn the highest-priority deterministic attention item into the dominant green hero; add compact native actions for Capture, Inbox, Farm, Monthly Review, and Chat; retain seasonal, cashflow, and recent-confirmed modules in the new grammar.
- **Verification:** Existing farm filtering and analytics remain unchanged; no-farm state remains honest; VoiceOver labels and 44-point targets pass code review; UI screenshot demonstrates the reference hierarchy.

### U3. Harmonize shell and Farm surfaces

- **Files:** `Sekebun/Views/Shell/AppShellView.swift`, `Sekebun/Views/Kebun/KebunView.swift`.
- **Approach:** Preserve the system TabView and toolbar, adopt the shared tint and surface grammar, keep capture as an explicit action rather than a fake tab, and align crop cards with the new light/dark visual system.
- **Verification:** Existing tab identities, capture sheet routing, active-farm selector, and oil-palm-before-durian UI tests remain valid.

### U4. Verify, review, install, and launch

- **Files:** `.impeccable/review/` screenshots and existing verification artifacts only.
- **Approach:** Generate the project, run focused tests and the repository audit, build for Simulator, inspect one light and one dark/large-type pass, run independent design and code review, then build signed for the paired phone, install, and launch.
- **Verification:** `Scripts/audit-cp0.sh`, `xcodegen generate`, focused tests, generic Simulator build, screenshot evidence, `xcrun devicectl device install app`, and `xcrun devicectl device process launch` all produce recorded results. Build success alone does not satisfy device delivery.

## Verification Contract

- Styling-only work uses a deliberate no-unit-test exception; replacement evidence is compilation, existing UI-contract tests, accessibility review, and simulator screenshots.
- Run `git diff --check` and `Scripts/audit-cp0.sh`.
- Run `xcodegen generate` before authoritative builds because a new Swift source is added.
- Build and run on an available iPhone Simulator; capture light and dark/large-type screenshots into `.impeccable/review/`.
- Run the focused farm-order/UI contract where simulator infrastructure permits.
- Build with the repository's automatic signing for physical iPhone `gogi`, install, and launch the installed bundle.

## Definition of Done

- Sekebun visibly inherits the reference's hierarchy and finish without becoming a logistics clone.
- Today leads with trustworthy farm priority, explicit freshness, and safe actions.
- The shell remains recognizably native and every trusted routing/confirmation boundary is unchanged.
- Farm presents only oil palm then durian in the active beta.
- Light, dark, Dynamic Type, VoiceOver semantics, Reduce Motion behavior, and small-screen layout have proportional evidence.
- The signed app is installed and launched on the connected iPhone, or the exact external device blocker is reported.
- No unrelated local changes are overwritten, staged, committed, or pushed.
