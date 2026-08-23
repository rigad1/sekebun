---
title: Sekebun strategy
status: active
updated: 2026-08-09
---

# Sekebun strategy

## Product thesis

Smallholder farm owners already possess valuable operational knowledge, but it is scattered across WhatsApp, paper, camera rolls, receipts, and memory. Sekebun should turn that evidence into a trustworthy operating picture without asking the owner to become a data-entry clerk.

## Primary user

One owner-operator who understands the farm but does not want complex software. The beta may involve helpers sending evidence, but the owner is the person who reviews consequential facts and makes decisions.

## Product promise

Sekebun is the most frictionless way for a smallholder owner to:

1. capture field evidence;
2. confirm what it means;
3. see the farm update correctly; and
4. be reminded of the few things that need a decision.

## Crop focus

- Primary: oil palm (`sawit`).
- Secondary: durian.
- Outside the active beta: rice and coffee.

Oil palm owns the default dashboard story, capture examples, operational rules, zoning model, and first acceptance tests. Durian validates that the product can handle a different lifecycle without becoming generic.

## Strategic pillars

### 1. Trustworthy ingestion

Receipts, invoices, WhatsApp screenshots or text, photos, notes, observations, and documents enter one inbox. Original evidence remains intact. AI proposes destination and meaning, and the owner confirms or files it.

### 2. Farm-specific operating picture

Dashboards are composed from a small library of crop- and stage-aware modules. The owner chooses what matters—completion, yield, cash, payment, or timing—without designing a dashboard from scratch.

### 3. Decision resurfacing

Sekebun resurfaces fertilizer, pruning, pest/site checks, harvest cadence, yield comparisons, payments, and evidence staleness. Every recommendation explains why it appeared and links to supporting records.

## August TestFlight outcome

An invited tester can capture or share evidence, understand the proposal, choose the correct farm and destination, confirm or file it, and immediately find the saved result and original source again. The beta should be reliable with oil palm and durian before it is broad.

## Measures of success

- No confirmed record is routed to the wrong farm or crop in the acceptance suite.
- No imported evidence silently disappears; its state is visible.
- A routine review can be completed without reading a seven-field generic form.
- Quantity, unit price, total, payment state, and destination are simultaneously understandable when relevant.
- Every displayed operational or financial number can open its confirmed records and source evidence.
- Beta feedback can be traced to a plan, fix, verification result, and reusable learning.

## Deliberate non-goals for TestFlight

- Rice or coffee operations.
- A marketplace or multi-tenant team administration system.
- Fully autonomous record creation.
- Arbitrary AI-generated dashboard layouts.
- Comprehensive accounting, inventory, payroll, or agronomy diagnosis.
- Multi-attachment document management and voice transcription unless required by real beta evidence.

## Current highest risks

1. Farm and crop routing integrity.
2. Evidence types being forced into `Activity`.
3. A cluttered extraction and review experience.
4. Demo fixtures masking real empty/onboarding states.
5. Client-side provider credentials for external live AI.
6. Free-text blocks being insufficient for different palm-age zones.
