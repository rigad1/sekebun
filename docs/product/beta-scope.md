---
title: August 2026 TestFlight scope
status: proposed
target: 2026-08-31
---

# August TestFlight scope

## Beta user

One smallholder farm owner using an iPhone. Helpers may send WhatsApp evidence, but account roles, invitations, and collaboration permissions are deferred.

## Must work

### Capture and inbox

- Capture or share a receipt, WhatsApp screenshot/text, owner note, field photo/observation, and generic document.
- Retain and reopen the original evidence after app restart.
- Show a visible delivery state: queued, imported, needs review, saved, filed only, failed, or duplicate suspected.
- Retry failed share imports without silently losing or duplicating them.

### Human review

- Show what the source says separately from what Sekebun inferred or calculated.
- Let the owner choose the correct farm, oil palm or durian context, and optional block/zone.
- Show quantity, unit price, total, payment state, and destination together when relevant.
- Allow: save operation, save financial record, save note/observation, file only, or discard.
- Confirm all related writes atomically and display exactly where the result was saved.

### Farm records

- Never associate a crop/block with a different farm.
- Make new confirmed records appear immediately in the correct farm history and relevant metric.
- Let every metric open its contributing records and original evidence.
- Support explicit oil-palm zones/blocks with area and planting year or age band.

### Resurfacing

- Oil palm: harvest/yield cadence, fertilizer evidence, pruning/site check, payment/receivable.
- Durian: stage-aware pruning/spray/site observation and harvest/cost history.
- Explain each item with evidence date, reason, and source links.

### Release safety

- No provider API secret in the distributed client.
- Synthetic/demo mode is clearly separate from a real owner farm.
- Core trust, routing, duplicate, offline/retry, and persistence paths are tested.

## Should work if time permits

- A small module library that lets the owner show/hide and reorder a few farm-specific sections.
- Search by farm, block, date, operation, document kind, sender/counterparty, and payment state.
- Lightweight correction history for reviewed fields.

## Deferred

- Rice and coffee.
- Multi-user permissions and staff workflows.
- Voice transcription.
- Multi-page OCR and advanced document management.
- Planting-unit subdivisions beneath blocks.
- Arbitrary AI-generated dashboards.
- Automated agronomy prescriptions.
- Full accounting, payroll, stock, or procurement systems.

## Go/no-go rule

Do not invite external testers if farm/crop routing, provider-secret handling, or evidence recovery remains unresolved. A narrower reliable beta is a better result than a broad untrustworthy one.
