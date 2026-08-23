---
artifact_contract: "ce-handoff/v1"
created_at: "2026-08-09T11:58:54Z"
title: "Sekebun beta foundation session handoff"
summary: "Continue Sekebun from the clarified palm-first beta strategy, preserving today's local work and finishing P0 farm routing before further UI polish."
keywords: ["sekebun", "ios", "oil-palm", "durian", "farm-routing", "testflight"]
cwd: "/Users/rigad/Desktop/sekebun"
resume_focus: "Inspect and safely preserve the current local work, then continue Slice 1: explicit active-farm state and farm-scoped capture, import, inbox, and dashboard behavior."
repository: "sekebun"
repo_root_sha: "1e38684391250d2e454860bd7d09995fa5a40e97"
branch: "codex/public-release"
head: "1e38684391250d2e454860bd7d09995fa5a40e97"
worktree_path: "/Users/rigad/Desktop/sekebun"
---

# Sekebun beta foundation handoff

## What the user wants

Sekebun should become a simple, trustworthy iPhone app for one smallholder farm owner. Oil palm is the primary beta crop and durian is secondary. The owner captures receipts, WhatsApp screenshots or text, photos, notes, observations, and documents; Sekebun preserves the source, proposes meaning and destination, asks the owner to confirm consequential facts, and later resurfaces evidence-backed decisions.

The user is nontechnical, budget-constrained, and can contribute roughly 10 hours per week. Explain work in product language before implementation detail. The target is an August 2026 TestFlight beta, but Apple Developer Program enrolment is currently an external blocker.

## Authoritative references

Read these before proposing or changing code:

1. `AGENTS.md` — active product and engineering rules, especially no silent first-farm routing and one writer per worktree.
2. `STRATEGY.md:9-77` — product thesis, oil-palm/durian scope, TestFlight outcome, and current highest risks.
3. `docs/plans/2026-08-09-001-beta-foundation-plan.md:12-174` — canonical seven-slice implementation plan. Slice 1 is active.
4. `docs/solutions/2026-08-09-cross-farm-confirmation-guard.md:20-51` — verified model-level ownership fix and what remains open.
5. `docs/releases/2026-08-testflight.md` — current release gates and `not-ready` verdict.
6. `docs/design/inbox-review.md` — proposed design contract only; it is not implemented product behavior.

Do not replace the canonical beta plan with a new broad plan unless the verified repository state materially invalidates it.

## What is genuinely complete

- A working SwiftUI/SwiftData prototype exists with capture, extraction proposals, Inbox review, confirmation, farm views, dashboards, evidence links, rules, and chat.
- `Activity.confirm` now rejects a crop belonging to a different farm.
- The Review destination picker filters crops to the selected farm and clears an invalid crop when the farm changes.
- A two-farm regression test proves mismatch rejection creates no activity and leaves the proposal pending.
- The verified trust suite reported 11 passing tests on an iPhone 17 Pro iOS 27 simulator.
- A provisional silver Sekebun `S` brand icon has replaced the carrot icon and is reused in AI processing, Chat, and Settings.
- Product strategy, architecture notes, decisions, workflows, design research, release gates, and the Compound Engineering structure now exist in the repository.

## What is partial or not built

- Farm-routing safety is partial. Capture, share import, Today, Farm, and other paths still use fetch order or global queries.
- Rice and coffee still appear in live fixtures, aliases, rules, samples, and parts of the UI. Preserve their persisted enum cases until there is a safe migration, but remove them from active beta behavior in Slice 2.
- The calm Inbox/review flow is documented and prototyped but has not replaced the current five-stage extraction theatre.
- Evidence cannot yet intentionally finish as `filed only`; proposals are still forced toward `Activity`.
- Stable `FarmBlock`/zone identity, separate financial/payment records, deterministic evidence-linked resurfacing, real onboarding, and a controlled AI backend are not built.
- TestFlight is not ready. Provider secrets must not ship inside an external beta client.

## Fragile machine-local state

The worktree is dirty and all current work is still local. At capture time:

- Branch: `codex/public-release`
- HEAD/base: `1e38684` (`Initial public release of Sekebun`)
- Modified tracked files include `.gitignore`, `README.md`, the Xcode project, `DomainModels.swift`, app-icon metadata, capture/chat/review/shell views, and `TrustInvariantTests.swift`.
- The old carrot icon is deleted locally.
- New untracked work includes `AGENTS.md`, `PRODUCT.md`, `STRATEGY.md`, `.orchestration/`, brand assets/components, and the `docs/` and `todos/` structures.

Do not discard, reset, overwrite, or blindly reformat this work. Run `git status`, inspect the actual diff, and explain the checkpoint boundary to the user before committing. A commit or push still requires the user's authorization.

## Verification already recorded

`.orchestration/state.json` records:

- `git diff --check`
- `Scripts/audit-cp0.sh`
- Compound Engineering v3.21.4 health check
- `xcodebuild` SekebunTests on iPhone 17 Pro simulator: 11 passed, 0 failed

Reverify after any implementation. A successful build alone does not prove farm routing or persistence behavior.

## Exact next product slice

Continue `docs/plans/2026-08-09-001-beta-foundation-plan.md` Slice 1 only:

1. Introduce explicit active-farm state instead of relying on `farms.first` or fetch order.
2. Scope capture, share import, Today, Farm, Inbox destination choices, and crop queries to the active farm.
3. Preserve discoverable unassigned evidence when no farm exists; never silently invent a destination.
4. Add end-to-end two-farm tests proving capture/import/dashboard records cannot cross farms.
5. Run proportional tests and record the reusable solution before moving to Slice 2.

Do not start blocks, widgets, broad knowledge-management schemas, the backend, or another logo iteration inside this slice. After Slice 1 is verified, the next planned slice removes rice and coffee from active beta UI and fixtures while preserving legacy persisted values.

## New-session operating instruction

Orient from this handoff and verify the live repository before acting. Explain the recovered state to the user in plain language, recommend the Slice 1 continuation, and wait for their confirmation before making changes. When implementation is approved, use the installed Compound Engineering workflow and keep one writer in the worktree.
