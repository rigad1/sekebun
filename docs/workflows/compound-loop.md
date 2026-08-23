---
title: Sekebun compound engineering loop
status: active
updated: 2026-08-09
---

# Compound engineering loop

The point is not to maximize agent count. The point is for each piece of work to leave Sekebun easier to understand, change, and trust.

## 1. Strategy

Check `STRATEGY.md` and the beta release file. If the request adds a crop, platform, user role, or major system, treat it as a scope decision before planning.

## 2. Brainstorm requirements

Define the owner, decision, problem, flows, boundaries, and acceptance examples. Use read-only agents in parallel for codebase, domain, design, and documentation research. Save the product contract in `docs/brainstorms/`.

## 3. Plan implementation

Create one canonical plan in `docs/plans/`. Name exact files, invariants, vertical slices, tests, risk, migration/rollback behavior, and proof. Plans should make implementation mostly mechanical.

## 4. Work

Use one writer in one worktree. Implement the smallest vertical slice that creates owner value. Run focused checks after each coherent change. Keep `.orchestration/state.json` current.

## 5. Simplify

Remove accidental complexity, dead demo machinery, duplication, and premature abstractions introduced by the slice. Do not simplify away provenance, validation, or recovery behavior.

## 6. Review

Use independent read-only reviewers for:

- data integrity and migrations;
- SwiftUI behavior/accessibility;
- security/privacy;
- operational credibility;
- simplicity and scope;
- tests and release readiness.

Prioritize findings as P0 through P3. The writer fixes accepted P0/P1 items and reruns proof.

## 7. Compound

Capture a reusable learning in `docs/solutions/` with YAML metadata, problem, cause, solution, verification, prevention, and links. Update `AGENTS.md` only when the lesson is a durable rule that future agents should always follow.

## Recommended Codex invocations after restart

```text
$ce-brainstorm <outcome>
$ce-plan
$ce-work
$ce-simplify-code
$ce-code-review
$ce-test-xcode
$ce-compound
```

Use `$ce-debug` for a reproducible bug such as wrong-farm routing. Do not use `$lfg` until the plan, tests, backend boundary, and repository trust are strong enough for autonomous shipping behavior.

## Three review questions for the owner

1. What was the hardest decision?
2. Which alternative was rejected, and why?
3. What remains least certain?
