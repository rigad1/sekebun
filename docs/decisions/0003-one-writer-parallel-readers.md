---
id: ADR-0003
title: One writer with parallel read-only agents
status: accepted
date: 2026-08-09
---

# One writer with parallel read-only agents

## Decision

Use multiple agents for independent research and review, but allow only one agent to edit an active worktree at a time.

## Why

Parallel thinking increases coverage. Parallel edits to shared Swift models, project files, fixtures, and plans increase conflict and make ownership unclear. A single writer preserves a coherent plan/diff/review loop.

## Consequences

- Every delegated task states read/write permission.
- Review agents report findings; the writer applies accepted fixes.
- Separate worktrees may be used for truly independent implementation slices.
- `.orchestration/state.json` records the active writer and phase.
