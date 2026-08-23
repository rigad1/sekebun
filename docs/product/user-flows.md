---
title: Core user flows
status: active
updated: 2026-08-09
---

# Core user flows

## Flow 1: first farm setup

1. Owner names the farm and optionally adds its location.
2. Owner adds oil palm, durian, or both.
3. For oil palm, owner describes blocks/zones: name, area, planting year or age, productive state, and what matters most.
4. Sekebun proposes a small dashboard module set.
5. Owner keeps, hides, or reorders modules.

The setup may start conversationally, but the saved result is explicit structured data that the owner can inspect and edit.

## Flow 2: capture or share evidence

1. Owner writes a note, selects a photo/document, or shares from another app.
2. Sekebun immediately acknowledges receipt and preserves the source.
3. A brief state says what is happening, such as “Reading receipt…” or “Reading WhatsApp screenshot…”.
4. The inbox item appears even if extraction is offline or fails.
5. Sekebun proposes zero or more outcomes; it never invents a required farm/block identifier.

## Flow 3: review

The review screen answers four questions in order:

1. **What is the source?** Preview and source metadata.
2. **What happened?** Plain-language proposal plus relevant values.
3. **Where and when?** Farm, block/zone, crop context, date.
4. **What will be saved?** Operation, finance, observation/note, task, or file only.

The owner edits only uncertain or consequential fields, then confirms. A success result says, for example, “Saved sale and unpaid revenue to Kebun X · Palm Block D,” with a direct link.

## Flow 4: file knowledge without an activity

1. Owner shares a letter, agreement, invoice awaiting action, or reference note.
2. Sekebun suggests a document kind and farm/block tags.
3. Owner chooses “File only” or adds a task/decision.
4. The item remains searchable and can support later insights without creating a fake farm activity.

## Flow 5: dashboard to evidence

1. Owner sees a metric or attention item.
2. Tapping opens its explanation and contributing confirmed records.
3. Tapping a record opens the exact source evidence and review history.
4. Stale or incomplete evidence is labelled instead of shown as healthy.

## Flow 6: decision resurfacing

1. A deterministic rule or bounded model notices a due, stale, unusual, or unresolved condition.
2. Sekebun creates a derived insight linked to source record IDs.
3. The owner dismisses, completes, snoozes, or captures new evidence.
4. New confirmed evidence recomputes or closes the insight.

## Failure behavior

- No farm: keep the item unassigned and ask where it belongs.
- Extraction failure: keep source evidence and offer manual filing/review.
- Duplicate: show the earlier item and let the owner inspect it.
- Offline: keep queued state and retry visibly.
- Cross-farm crop: block confirmation in the model layer.
- Partial financial data: preserve missing values; do not guess payment or totals.
