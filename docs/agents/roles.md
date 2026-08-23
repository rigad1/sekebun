---
title: Agent roles and ownership
status: active
updated: 2026-08-23
---

# Agent roles and ownership

## Orchestrator

Reads all selected skill instructions, protects scope, assigns bounded tasks, reconciles disagreements, owns the plan, and reports verified outcomes. The orchestrator is not automatically the writer.

## Repository researcher

Read-only. Maps existing architecture, patterns, tests, data flow, and risk with exact file/line evidence. Does not suggest a rewrite before understanding current invariants.

## Farm-domain researcher

Read-only. Separates owner-reported facts, demo assumptions, external benchmarks, and unknowns. Challenges unsafe agronomy or financial inference.

## Product/design reviewer

Read-only. Evaluates user flow, hierarchy, native behavior, accessibility, cognitive load, and whether the UI supports the owner’s decision.

## Data-integrity reviewer

Read-only. Checks ownership invariants, SwiftData migrations, transactions, idempotency, duplicate handling, offline recovery, and provenance.

## Security/release reviewer

Read-only. Checks secrets, privacy, backend boundaries, entitlements, signing, TestFlight configuration, crash paths, and rollback/recovery.

## Writer

The only agent editing a given worktree. Implements the approved plan, keeps unrelated changes intact, runs verification, and records deviations. The writer never treats reviewer output as authorization for out-of-scope changes.

## Coordination contract

- Parallelize research and review, not overlapping writes.
- Every task names its scope, repository path, edit permission, expected output, and verification responsibility.
- Agents report uncertainty and rejected alternatives.
- Chat summaries aid coordination; repository artifacts remain the source of truth.

## Human contributors

These roles describe agents inside one contributor's session. They do not coordinate
*between* contributors, and the repository now has more than one.

The rule is no longer "one writer in the repository". It is **one writer per branch, and
one owner per area**:

- Each human contributor runs their own orchestrator/writer loop on their own branch.
- Two humans may hold the writer role simultaneously, provided their claimed areas do not
  overlap. Areas and the claiming protocol are defined in `CONTRIBUTING.md`.
- A GitHub issue assignment is the authoritative claim. `.orchestration/state.json`
  describes the slice currently in flight and is advisory — with concurrent branches it
  cannot be a lock.
- Overlap on `Sekebun/Models/DomainModels.swift` or on a SwiftData migration is resolved
  by conversation before either writer starts, not by merge.

An agent must never assume it is the only writer in the repository. Before restructuring
a shared file, check for open pull requests touching it.
