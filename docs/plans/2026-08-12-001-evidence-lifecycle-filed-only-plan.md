---
title: Sekebun evidence lifecycle and filed-only plan
date: 2026-08-12
artifact_readiness: implementation-ready
execution: code
product_contract_source: docs/brainstorms/2026-08-09-beta-foundation-requirements.md
status: ready
product_contract_preservation: unchanged
---

# Sekebun evidence lifecycle and filed-only plan

## Goal Capsule

Complete beta-foundation Slice 4 without widening into new finance, document, task, block, search, or backend systems. Every accepted source remains immutable and visible through failure, duplicate detection, retry, restart, activity confirmation, or intentional filing. File only creates no `Activity` and no dashboard metric.

## Product Contract

- Preserve R2, R5, R6, R8, and R9 plus AE3-AE5 from `docs/brainstorms/2026-08-09-beta-foundation-requirements.md`.
- SourceEvidence remains immutable source truth.
- AI proposes; owner actions change lifecycle state.
- A duplicate is surfaced, not silently discarded.
- No farm is required to file evidence; no farm may be guessed.

## Scope Boundaries

In scope: durable lifecycle state, retryable failure, same-fingerprint duplicate visibility, immutable versioned proposal provenance, filed-only completion, compact Inbox/Review presentation.

Deferred: multiple confirmed record types, `FinancialRecord`, `DocumentRecord`, tasks, blocks, search, queue-history UI, controlled AI backend, broad polish, and unrelated bug fixing.

## Key Technical Decisions

1. Lifecycle belongs to persisted app data, not only the share-extension queue.
2. Proposal provenance is an immutable versioned snapshot; mutable corrected fields do not rewrite what extraction originally observed or inferred.
3. Filed-only is a distinct terminal draft state and an idempotent trusted-model operation.
4. Semantic duplicates retain their newly accepted source and point to the earlier source; they cannot create an activity until deliberately resolved.
5. Retry retains the same SourceEvidence and preserves prior proposal/failure history rather than overwriting source truth.
6. Additive/defaulted persistence is used for this slice. A full archived V1 migration fixture remains a release gate and must not be claimed here.

## Implementation Units

### U1. Persist lifecycle and proposal provenance

**Files:** `Sekebun/Models/DomainModels.swift`, extraction/import call sites, `SekebunTests/TrustInvariantTests.swift`.

Add explicit evidence lifecycle/duplicate linkage and a versioned Codable proposal snapshot containing extraction mode, model, created time, and observed/inferred fields. Defaults must keep existing stores readable. Source payload fields remain private-set and unchanged.

**Verification:** focused model checks show defaults decode and proposal provenance survives owner edits.

### U2. Add trusted filed-only completion

**Files:** `Sekebun/Models/DomainModels.swift`, `Sekebun/Services/FarmRouting.swift`, `SekebunTests/TrustInvariantTests.swift`.

Add a filed terminal state and idempotent `ExtractionDraft.fileOnly` operation. It requires pending draft plus retained evidence, creates no Activity, needs no farm/crop/activity/date, stamps completion, and saves transactionally.

**Verification:** file-only twice yields one filed draft, zero Activities, retained source, and state survives reopen.

### U3. Surface retry and duplicates through import

**Files:** `Shared/ShareInboxStore.swift`, `Sekebun/Services/SharedInboxImporter.swift`, `Sekebun/Services/ExtractionService.swift`, `SekebunTests/TrustInvariantTests.swift`.

Persist evidence before extraction; consume queue payload only after durable save. Exact payload-ID replay remains idempotent. Same-fingerprint re-share becomes a visible duplicate linked to the original. Explicit extraction failure creates a retryable visible draft; retry reuses the source and requires an explicit destination.

**Verification:** focused service checks cover queue retention on save failure, ID replay, fingerprint duplicate, failed extraction, and same-source retry.

### U4. Enable the minimal Inbox and Review lifecycle UI

**Files:** `Sekebun/Views/Inbox/InboxView.swift`, `Sekebun/Views/Review/ReviewProposalView.swift`, `Sekebun/Services/EvidenceReviewPresentation.swift`, `SekebunUITests/CP4DemoFlowUITests.swift` only if a narrow assertion is inexpensive.

Expose Ready to review, Needs attention, Duplicate, Saved, and Filed. Failure offers Try again and Review manually. Duplicate names and links the original. Enable File only for eligible pending drafts and give an exact receipt stating no farm record was created.

**Verification:** code-level state/action review plus one focused assertion if practical; no broad simulator suite in this token-efficient pass.

## Verification Contract

- Required: `git diff --check`.
- Required: focused non-simulator/model checks for filed-only, retry, duplicate, and provenance when practical.
- Optional: project generation or generic build only if project membership changes or compilation risk is unclear.
- Deferred: full unit/UI suites, broad simulator QA, device VoiceOver, archived V1 migration proof, and unrelated bug fixing.

## Definition of Done

- AE3-AE5 have narrow implementation evidence.
- No flow overwrites or deletes user SourceEvidence.
- Filed-only and duplicates create no Activity or metric.
- Retry preserves the original source and is explicitly user-triggered.
- No new finance/document/task/block/backend scope is introduced.
- Diff review finds no unresolved in-scope P0/P1 data-loss or wrong-farm issue.
- No staging, commit, push, or PR without separate user approval.
