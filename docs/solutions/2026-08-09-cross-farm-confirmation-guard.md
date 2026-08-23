---
title: Explicit active-farm routing across capture, review, dashboards, and chat
date: 2026-08-09
last_updated: 2026-08-09
category: architecture-patterns
module: Farm Routing and SwiftData UI
problem_type: architecture_pattern
component: service_object
severity: high
applies_when:
  - Multiple farms share one SwiftData store and persistent tab roots
  - Evidence can arrive before the owner selects a destination farm
  - Asynchronous UI work can outlive an active-farm change
tags:
  - farm-routing
  - swiftdata
  - source-evidence
  - human-in-the-loop
  - query-scoping
  - async-isolation
---

# Explicit active-farm routing across capture, review, dashboards, and chat

## Context

Farm identity was previously inferred in several places from the first fetched model. That is unsafe once the store contains multiple farms: fetch order is not user intent, and a correct model-layer crop ownership check alone cannot stop another farm's records, chat context, or confirmation animation from appearing in the current UI.

The durable contract is that the owner selects an active farm explicitly. A missing or stale selection means unassigned, never “use the first farm.” `FarmRouting` validates the stored identifier and supplies exact predicates and destination helpers (`Sekebun/Services/FarmRouting.swift:4-47`).

## Guidance

Use the active farm ID as an explicit input at every routing boundary:

- Scope persistent tab-root `@Query` values with predicates built from the active farm. The no-farm predicates fetch no farm records, while Inbox deliberately includes both the selected farm and unassigned drafts (`Sekebun/Services/FarmRouting.swift:13-35`).
- Build extraction destinations only from the exact selected farm and that farm's crops. If no valid farm is selected, return no destination (`Sekebun/Services/FarmRouting.swift:89-106`).
- Preserve source evidence when no destination exists. Shared imports store the immutable evidence and create a pending unassigned fallback draft without running extraction (`Sekebun/Services/SharedInboxImporter.swift:83-138`).
- Let review repair unassigned evidence through an explicit owner choice. Offer crops only after a farm has been chosen, and never offer a crop outside the active farm when one exists (`Sekebun/Services/FarmRouting.swift:55-71`).
- Treat asynchronous UI state as farm-scoped. Chat cancels its in-flight request, clears the conversation, and rejects late responses when the active farm changes (`Sekebun/Views/Chat/ChatView.swift:92-94`, `Sekebun/Views/Chat/ChatView.swift:214-252`).
- Put farm identity on delayed confirmation events and validate it both before and after delays. A farm switch cancels and clears the pending toast (`Sekebun/Services/DemoClock.swift:12-24`, `Sekebun/Views/Shell/AppShellView.swift:100-105`, `Sekebun/Views/Shell/AppShellView.swift:142-180`).

Keep the model invariant as the final trust boundary: a crop selected for confirmation must belong to the proposed farm. UI filtering narrows choices, but model validation protects imports, stale drafts, and programmatic callers.

## Why This Matters

Farm scope is provenance, not presentation state. If routing is inferred independently in each screen, the app can display plausible but wrong numbers, send another farm's confirmed records to chat, or attach newly captured evidence to the wrong destination. An explicit shared contract makes “unassigned” a safe state and keeps every derived view traceable to the owner's selection.

Predicate-backed queries also avoid loading every farm's activities, crops, and drafts into each persistent `TabView` root merely to discard them in memory.

## When to Apply

- Any capture or import path that proposes a farm, crop, block, person, or counterparty.
- Any dashboard, Inbox, or chat query backed by a shared multi-farm store.
- Any delayed task, animation, toast, or network response whose result is meaningful only for the farm active when it started.
- Any review flow that must repair unassigned evidence without silently assigning it.

## Examples

Unsafe destination inference:

```swift
let farm = farms.first
let crops = allCrops.filter { $0.farmID == farm?.id }
```

Explicit routing:

```swift
let activeFarmID = FarmRouting.activeFarmID(
    storedValue: storedActiveFarmID,
    farms: farms
)
let destination = FarmRouting.destination(
    activeFarmID: activeFarmID,
    farms: farms,
    crops: crops
)
```

The regression suite covers exact destination crops, two-farm dashboard and Inbox separation, unassigned review repair, selected-farm share import, no-farm share import, cross-farm confirmation rejection, and confirmation-event farm identity ([TrustInvariantTests.swift](../../SekebunTests/TrustInvariantTests.swift), lines 80-124 and 424-699). The UI suite additionally proves that switching to no active farm clears prior grounded chat context ([CP4DemoFlowUITests.swift](../../SekebunUITests/CP4DemoFlowUITests.swift), lines 65-90).

## Verification

- `SekebunTests/TrustInvariantTests.swift`: 16 tests passed, 0 failures.
- `SekebunUITests/CP4DemoFlowUITests.swift`: 3 tests passed, 0 failures on iPhone 15 Pro, including the farm-switch chat isolation flow.
- Generic iOS Simulator build, `Scripts/audit-cp0.sh`, project regeneration, and `git diff --check` completed successfully for the slice.

## Related

- `docs/plans/2026-08-09-001-beta-foundation-plan.md`
- `docs/handoffs/2026-08-09-farm-routing-session.md`
