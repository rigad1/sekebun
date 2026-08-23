---
id: TODO-001
priority: P0
status: ready
title: Enforce farm routing integrity
plan: docs/plans/2026-08-09-001-beta-foundation-plan.md
---

# Enforce farm routing integrity

## Evidence

Capture and share import choose the first farm; review lists crops across farms; confirmation validates existence but not farm ownership; dashboard surfaces can aggregate global records beneath the first farm label.

## Impact

An inbox item can appear not to sync or can be saved/displayed under inconsistent farm context.

## Acceptance

- Explicit active farm or intentional unassigned state.
- Every destination picker and query is farm scoped.
- [x] Model confirmation rejects a crop from another farm.
- Two-farm unit and UI/service acceptance tests pass.
- Share import never depends on fetch order.

## Progress

On 2026-08-09, model confirmation gained a cross-farm crop guard, review choices became farm-filtered, and the new two-farm unit regression passed. Active-farm routing and end-to-end share/UI coverage remain.
