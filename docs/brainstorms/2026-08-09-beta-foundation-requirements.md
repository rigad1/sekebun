---
title: Sekebun beta foundation requirements
date: 2026-08-09
artifact_readiness: requirements-only
product_contract_source: conversation-and-repository-audit
status: accepted-direction
---

# Sekebun beta foundation requirements

## Goal capsule

Make Sekebun a trustworthy palm-oil-first, durian-second beta where one owner can send messy evidence, review a calm proposal, save it to the correct place or file it, and later use it for decisions.

## Actors

- **A1 Owner:** captures/reviews evidence and makes decisions.
- **A2 Helper/source sender:** may appear in evidence but has no beta account or permission model.
- **A3 Extraction system:** proposes; never confirms.

## Requirements

- **R1 Crop boundary:** active beta UI and behavior support oil palm and durian only, oil palm first.
- **R2 Evidence durability:** every accepted input remains recoverable across extraction failure and restart.
- **R3 Explicit destination:** farm and optional block/crop destination are explicit; no first-row default.
- **R4 Ownership integrity:** a block/crop must belong to the selected farm, enforced by trusted model code.
- **R5 Multiple outcomes:** evidence may create an operation, finance, note/observation, task, or filed-only knowledge.
- **R6 Human authority:** consequential outputs require owner confirmation.
- **R7 Review clarity:** source, inference, calculation, missing data, quantity, price, total, payment, and destination are clear together when relevant.
- **R8 Provenance:** confirmed metrics and insights link to records and original evidence.
- **R9 Visible lifecycle:** queued/imported/review/saved/filed/failed/duplicate states are visible.
- **R10 Resurfacing:** initial insights are small, explainable, and evidence-linked.
- **R11 Secure beta:** provider secrets are not distributed in the client.
- **R12 Legacy safety:** rice/coffee persisted values are not destructively removed without migration proof.

## Key flows

- **F1:** share WhatsApp palm sale -> review -> save operation + unpaid finance -> correct block/dashboard.
- **F2:** upload fertilizer receipt -> review -> save expense and optional application, or file only.
- **F3:** add durian photo observation -> correct block -> save observation -> later site-check insight.
- **F4:** upload letter -> file only -> searchable -> optional task.
- **F5:** open a dashboard number -> records -> source evidence.

## Acceptance examples

- **AE1:** Two farms exist. A crop from Farm B cannot be confirmed with Farm A.
- **AE2:** A sale row shows kilograms, price per kilogram, total, and unpaid state.
- **AE3:** An extraction failure leaves the original item visible with retry/manual options.
- **AE4:** Re-sharing identical evidence surfaces the previous import and creates no duplicate confirmed record.
- **AE5:** A letter can be filed without an activity.
- **AE6:** Coffee/rice do not appear in normal beta UI or samples, while legacy stored values remain readable.

## Deferred

Multi-user permissions, rice/coffee, arbitrary dashboards, voice, planting units, full accounting, and autonomous agronomy advice.

## Open questions

- Which real block identifiers and age representation does the owner use?
- Which backend and authentication shape is small enough for TestFlight?
- Should the first beta support one farm or multiple farms in UI, while keeping the data model multi-farm-safe?
- Which three resurfacing rules have the highest operational value and safest evidence requirements?
