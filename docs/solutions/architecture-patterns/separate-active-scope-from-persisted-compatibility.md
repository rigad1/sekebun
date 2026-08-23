---
title: "Separate Active Product Scope from Persisted Compatibility"
date: 2026-08-11
category: architecture-patterns
module: "Beta crop scope and synthetic fixtures"
problem_type: architecture_pattern
component: service_object
severity: high
applies_when:
  - "A persisted enum has legacy values that must remain decodable but should not drive current product behavior"
  - "A deterministic synthetic fixture changes meaning across app versions"
tags:
  - swiftdata
  - crop-scope
  - backward-compatibility
  - synthetic-fixtures
  - idempotency
---

# Separate Active Product Scope from Persisted Compatibility

## Context

Narrowing a product does not automatically narrow its persisted schema. Sekebun's beta supports oil palm first and durian second, but existing SwiftData stores may still contain the persisted `kopi` and `padi` raw values. Deleting those enum cases would turn a product-scope decision into an unplanned data migration.

Deterministic demo data has the same separation problem. A changed fixture is a new synthetic story, not a safe in-place reinterpretation of an old identifier. If an earlier fixture may already have been edited or confirmed, a broad replacement can destroy evidence or owner decisions.

The durable pattern has two linked parts:

1. Keep persisted compatibility values stable and define active product scope as a separate domain policy.
2. Give changed synthetic fixtures new identities and replace an old fixture only behind a narrow, evidence-backed preservation guard.

## Guidance

### Treat persistence and active scope as two contracts

`CropType` remains the compatibility type: it retains all four raw values so current stores can decode them. The same type separately owns the active policy and its ordering through `supportedBetaCases`, `isSupportedInBeta`, and `presentationOrder` (`Sekebun/Models/DomainModels.swift:4-27`). Do not use `CaseIterable.allCases` as the live product catalogue.

```text
Persisted CropType values
        │ remain decodable
        ▼
supportedBetaCases / isSupportedInBeta / presentationOrder
        │
        ├── fresh seed data
        ├── extraction destinations and review choices
        ├── dashboard and Inbox projections
        └── chat, rules, and active UI
```

Put membership and priority in domain code rather than a view extension. That lets routing, fixtures, services, and UI consume one definition without making service behavior depend on SwiftUI presentation code.

Apply the policy at every active boundary, not only on the visible Farm screen:

- Fresh seed data creates oil palm and durian only (`Sekebun/Services/SeedData.swift:36-66`).
- Farm routing filters and orders crops before creating extraction destinations or review choices (`Sekebun/Services/FarmRouting.swift:50-80`).
- Activity and Inbox projections exclude records attached to unsupported crops while retaining safe farm-wide or unassigned records (`Sekebun/Services/FarmRouting.swift:88-123`).
- Chat and rules operate on supported crops rather than every persisted crop (`Sekebun/Views/Chat/FarmChatContext.swift:17-46`, `Sekebun/Services/RulesEngine.swift:30-50`).

Legacy presentation switch cases can remain for exhaustive decoding and deliberate compatibility surfaces. Their presence is not evidence that coffee or rice belongs in active beta behavior.

### Version changed synthetic stories instead of mutating identity

When a deterministic fixture changes meaning, mint a new seed version and new record identities. Slice 2 keeps the former pending-review version as `v1`, names the new set `v2`, retains the old draft identity ending in `003`, and gives the durian observation a new identity ending in `004` (`Sekebun/Services/FixturesCP1.swift:16-17`, `Sekebun/Services/FixturesCP1.swift:281-282`, `Sekebun/Services/FixturesCP1.swift:410-423`). Evidence fingerprints and draft seed versions are also built from the new version (`Sekebun/Services/FixturesCP1.swift:246-278`).

```text
Existing v1 draft ...003
        │
        ├── matches the guarded untouched-demo semantics
        │       └── delete its synthetic source evidence
        │           └── cascade its sole draft
        │               └── seed v2 durian observation ...004
        │
        └── edited, confirmed, non-synthetic, or otherwise outside the guard
                └── preserve v1 and suppress the v2 companion
```

The upgrade first finds the specific legacy identity and decides whether the new fixture may be seeded. A nonreplaceable legacy draft is preserved without adding an unexpected fourth review item (`Sekebun/Services/FixturesCP1.swift:24-36`). Replacement and reseeding occur inside the existing save-or-rollback transaction (`Sekebun/Services/FixturesCP1.swift:61-67`, `Sekebun/Services/FixturesCP1.swift:116-126`).

The current preservation guard requires a synthetic V1 draft that is pending, unedited, unconfirmed, attached to the expected farm/crop/activity and proposal values, plus synthetic V1 evidence with the expected identity, type, channel, text, sender, no activity, and exactly one draft (`Sekebun/Services/FixturesCP1.swift:284-318`). Relationship cardinality matters because deleting `SourceEvidence` cascades to its drafts, while linked activities are only nullified (`Sekebun/Models/DomainModels.swift:150-167`).

This is a narrow semantic identity guard, not byte-for-byte equality. The current matcher does not compare every immutable evidence field, including `contentFingerprint`, `capturedAt`, and `receivedAt`, nor every draft metadata field. Future fixture replacements should either include all fields whose change must imply preservation or explicitly document why an omitted field is irrelevant.

## Why This Matters

Persisted compatibility protects owner data; active scope protects product truth. Conflating them creates two opposite failure modes:

- Removing legacy enum cases can make an existing store unreadable before a migration and recovery path exists.
- Leaving all persisted cases active can leak unsupported crops into extraction, review, metrics, rules, chat, fixtures, or UI even when the Farm screen looks correct.

Fixture identity is similarly semantic. Reusing one identifier for a different business event makes provenance ambiguous. Adding a replacement unconditionally duplicates review work. Deleting based only on a version marker risks erasing a changed or confirmed record, and the evidence-to-draft cascade increases the cost of an incomplete guard.

The safe tradeoff is conservative: retain legacy compatibility data and preserve any synthetic fixture that falls outside the narrowly proven replacement case.

## When to Apply

- A persisted enum contains values that are no longer part of the live product.
- A beta or regional rollout supports a subset of a broader historical schema.
- Seed, demo, preview, or test fixtures may already exist in user-visible stores.
- A deterministic fixture changes crop, event meaning, source evidence, or confirmation workflow.
- Deleting a synthetic parent record has cascading relationship effects.

## Examples

Unsafe active-scope inference:

```swift
let betaCrops = CropType.allCases
```

Explicit compatibility plus policy:

```swift
enum CropType: String, Codable, CaseIterable {
    case durian, kopi, sawit, padi

    static let supportedBetaCases: [CropType] = [.sawit, .durian]
    var isSupportedInBeta: Bool { Self.supportedBetaCases.contains(self) }
}
```

Reusable upgrade checklist:

1. Preserve old raw values until a tested migration and recovery plan exists.
2. Define supported membership and ordering independently in domain code.
3. Gate creation, routing, query projections, metrics, insights, chat, rules, fixtures, and UI choices through that policy.
4. Test both fresh active-scope behavior and legacy-value save/reopen/decode.
5. When a deterministic story changes, mint a new seed version and new evidence/draft/activity identities.
6. Define the old fixture's semantic identity before permitting deletion.
7. Check synthetic provenance, pending state, edits, confirmations, activities, expected values, immutable metadata that matters, and relationship cardinality.
8. Delete only the proven synthetic source inside a transaction; otherwise preserve it and suppress an extra replacement.
9. Cover exact replacement plus edited, confirmed, and changed-metadata preservation branches.

## Verification

The regression suite encodes the two-contract boundary:

- Fresh seed order and absence of legacy crop rows: `SekebunTests/TrustInvariantTests.swift:150-164`.
- Supported routing and extraction destination order: `SekebunTests/TrustInvariantTests.swift:474-490`.
- Current-schema save, reopen, and decode of legacy coffee/rice values: `SekebunTests/TrustInvariantTests.swift:492-518`. This is compatibility coverage, not a migration test from an archived earlier schema.
- Pending-fixture count and idempotency: `SekebunTests/TrustInvariantTests.swift:234-263`.
- Untouched V1 replacement, edited V1 preservation, and confirmed V1 preservation: `SekebunTests/TrustInvariantTests.swift:265-313`.
- Farm UI order and absence of legacy crop cards: `SekebunUITests/CP4DemoFlowUITests.swift:68-85`.

The Slice 2 handoff records that these tests and the generic Simulator build passed before this learning was written (`docs/handoffs/2026-08-11-slice-2-beta-crop-scope.md:72-83`). No application or test code changed while documenting the pattern, so tests were not rerun.

## Related

- [Beta foundation plan](../../plans/2026-08-09-001-beta-foundation-plan.md)
- [Beta foundation requirements](../../brainstorms/2026-08-09-beta-foundation-requirements.md)
- [Palm-first, durian-second decision](../../decisions/0001-palm-first-durian-second.md)
- [Data model](../../architecture/data-model.md)
- [Slice 2 handoff](../../handoffs/2026-08-11-slice-2-beta-crop-scope.md)
- [Explicit active-farm routing](../2026-08-09-cross-farm-confirmation-guard.md)
