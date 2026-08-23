---
artifact_contract: "ce-handoff/v1"
created_at: "2026-08-11T00:00:00+07:00"
title: "Sekebun Slice 2 beta crop scope handoff"
summary: "Slice 2 is implemented and verified: active beta behavior is oil palm first and durian second, while legacy coffee and rice values remain safely decodable. Resume by inspecting the dirty tree, finishing the durable learning, and preparing a clean checkpoint without discarding prior work."
keywords: ["sekebun", "slice-2", "oil-palm", "durian", "legacy-crops", "swiftdata", "fixtures"]
cwd: "/Users/rigad/Desktop/sekebun"
resume_focus: "Verify the current Slice 2 diff, finish the interrupted ce-compound learning, then report or checkpoint the already-green implementation."
repository: "sekebun"
repo_root_sha: "1e38684391250d2e454860bd7d09995fa5a40e97"
branch: "codex/public-release"
head: "1e38684391250d2e454860bd7d09995fa5a40e97"
worktree_path: "/Users/rigad/Desktop/sekebun"
---

# Sekebun Slice 2 beta crop scope handoff

## User instruction for the next session

Continue from this file with GPT-5.6 Luna agents if that model is available. Keep the root agent as the only writer; agents may inspect and review read-only. If Luna is still unavailable, say so plainly and use the closest GPT-5.6 agent only after the user agrees.

Do not restart Slice 2, reset the repository, or discard the mixed local work. The implementation is complete and green; the immediate unfinished work is documentation/checkpointing.

## Product outcome now implemented

Normal beta behavior is restricted to oil palm and durian, with oil palm first. Coffee and rice remain in the persisted `CropType` enum so existing SwiftData stores can reopen, but they no longer drive fresh seed data, demo fixtures, capture aliases, extraction destinations, rules, chat context, dashboard scope, Farm cards, review crop choices, preview artifacts, or bundled sample images.

The scope contract is centralized in `CropType`:

- `supportedBetaCases == [.sawit, .durian]`
- `isSupportedInBeta` gates active behavior
- `presentationOrder` is domain-owned so services do not depend on a SwiftUI view extension
- `.kopi` and `.padi` remain unchanged persisted raw cases

Fresh installs create only palm and durian crops and active records. Existing legacy crop rows remain readable but are filtered from normal beta routes, metrics, rules, and choices.

## Important upgrade behavior

The former synthetic pending-review fixture ending in ID `...003` was a palm fertilizer receipt. Slice 2 replaces that demo story with a durian observation using a new v2 seed version and new ID ending `...004`.

Upgrade handling is deliberately narrow:

- The old v1 evidence is removed only when it exactly matches the untouched app-generated synthetic receipt.
- Replacement requires a pending, unedited, unconfirmed synthetic draft with the exact old crop, activity, quantities, notes, evidence identity, sender, and one-draft relationship.
- Edited, confirmed, non-synthetic, or otherwise changed records are preserved.
- When an old record is preserved, the new durian fixture is not added beside it, avoiding an unexpected fourth review item.

This is the sole narrow exception to immutable `SourceEvidence`, justified because it replaces exact app-generated demo data rather than user evidence.

## Main files changed for Slice 2

- `Sekebun/Models/DomainModels.swift`
- `Sekebun/Services/FarmRouting.swift`
- `Sekebun/Services/SeedData.swift`
- `Sekebun/Services/FixturesCP1.swift`
- `Sekebun/Services/ExtractionService.swift`
- `Sekebun/Services/RulesEngine.swift`
- `Sekebun/Views/Chat/FarmChatContext.swift`
- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Today/TodayView.swift`
- `Sekebun/Views/Inbox/InboxView.swift`
- `Sekebun/Views/Chat/ChatView.swift`
- `Sekebun/Views/Kebun/KebunView.swift`
- `Sekebun/Views/Kebun/CropPresentation.swift`
- `Sekebun/PreviewArtifacts/CP0PreviewFixtures.swift`
- `SekebunTests/TrustInvariantTests.swift`
- `SekebunUITests/CP4DemoFlowUITests.swift`
- `project.yml` and regenerated `Sekebun.xcodeproj/project.pbxproj`

The coffee/rice PNG files are retained on disk but excluded from the app target through `project.yml`; do not delete them without a separate decision.

## Verification evidence

All checks passed after the final review fixes:

1. `xcodegen generate`
2. `git diff --check`
3. `Scripts/audit-cp0.sh`
4. XcodeBuildMCP on iPhone 15 Pro: `SekebunTests/TrustInvariantTests` — 21 passed, 0 failed
5. XcodeBuildMCP on iPhone 15 Pro: `SekebunUITests/CP4DemoFlowUITests` — 4 passed, 0 failed
6. `xcodebuild -project Sekebun.xcodeproj -scheme Sekebun -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` — succeeded

The invariant suite covers fresh two-crop seed order, supported extraction, farm scoping, legacy store reopen/decode, safe untouched fixture replacement, and preservation of edited and confirmed v1 fixtures. The UI suite covers the sample capture/review/confirmation flow and asserts Farm shows only oil palm before durian.

## Review state

The Slice 2 code review used GPT-5.6 agents across correctness, project standards, tests, maintainability, performance, and Swift/iOS:

- No P0 or P1 findings.
- A P2 fixture idempotency issue was validated and fixed with the guarded v2 replacement described above.
- A P2 service-to-view ordering dependency was validated and fixed by moving `presentationOrder` into the domain model.
- A proposed UI test for unassigned in-app capture belongs to Slice 1 behavior and was not treated as a Slice 2 blocker; model/shared-import coverage already exists.
- Performance review found only a future scale risk: active-farm queries still load all records for that farm before small in-memory filters. This is acceptable for the documented one-smallholder beta but is not evidence of large-history performance.

An attempted external Claude/Opus adversarial peer produced no usable artifact because that organization disabled Claude Code subscription access (HTTP 403). This did not invalidate the local multi-lens review, but cross-model coverage is degraded.

## Why this handoff was created

The user requested Luna agents. Luna was not available in the current model list, so GPT-5.6 Terra agents were used with disclosure. The final `ce-compound` Solution Extractor then hit the account's agent-usage limit. Context and related-doc agents completed, but the durable learning was not written. The user asked for a Markdown handoff and will start a fresh session.

## Exact next steps

1. Run `git status --short` and inspect the live diff. Preserve all pre-existing branding, docs, Slice 1, and public-release changes.
2. Read `AGENTS.md`, this handoff, `docs/plans/2026-08-09-001-beta-foundation-plan.md` Slice 2, and `docs/brainstorms/2026-08-09-beta-foundation-requirements.md` AE6.
3. Spot-check the final crop scope and fixture guard in the current tree; do not reimplement them.
4. Finish `ce-compound` with one knowledge-track learning, suggested path:
   `docs/solutions/architecture-patterns/separate-active-scope-from-persisted-compatibility.md`
5. The learning should explain two linked rules:
   - active product scope is a separate contract from persisted enum compatibility;
   - changed synthetic fixtures need new identities and exact preservation guards.
6. Re-run at least `git diff --check`; rerun source/UI tests only if code changes.
7. Report completion. Do not stage, commit, push, or open a PR unless the user explicitly asks.

Suggested learning frontmatter:

```yaml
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
tags: ["swiftdata", "crop-scope", "backward-compatibility", "synthetic-fixtures", "idempotency"]
---
```

## Dirty-worktree warning

The branch is still `codex/public-release` at base HEAD `1e38684`, with extensive tracked and untracked local work from branding, documentation, Slice 1, and Slice 2. No commit, stage, push, reset, or destructive cleanup was performed in this session. Treat every unrelated change as user-owned.

## Resume command

In the new session, use:

```text
$compound-engineering:ce-handoff resume "/Users/rigad/Desktop/sekebun/docs/handoffs/2026-08-11-slice-2-beta-crop-scope.md"
```
