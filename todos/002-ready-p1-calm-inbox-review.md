---
id: TODO-002
priority: P1
status: ready
title: Redesign calm inbox and review flow
plan: docs/plans/2026-08-09-001-beta-foundation-plan.md
---

# Redesign calm inbox and review flow

## Evidence

The current extraction overlay runs five stages with a large evidence card, chips, scanning motion, progress, and assembly state. Review shows a seven-field generic form. Inbox rows hide quantity when a total exists and hard-code oil-palm titles for harvest/sale.

## Acceptance

- One brief source-kind processing state.
- Inbox and review follow `docs/design/inbox-review.md`.
- Quantity, unit price, total, payment state, and destination are legible together.
- Titles match the actual crop/outcome.
- Large Dynamic Type, VoiceOver, Reduce Motion, dark/light, and grayscale checks pass.
