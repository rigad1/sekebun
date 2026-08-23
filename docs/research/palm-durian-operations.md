---
title: Palm and durian operational research register
status: open
updated: 2026-08-09
---

# Palm and durian operational research register

This document separates owner-known operating context, demo assumptions, external benchmarks, and unanswered questions. It must not turn scenarios into observed farm facts.

## Owner-provided product context

- Oil-palm areas may contain zones with different ages and lifecycle needs.
- Useful comparisons include yield, fertilizer, pruning, pesticides/site checks, re-harvest timing, costs, revenue, payment state, and completion.
- Different owners prioritize different outcomes; some care most about completion, others about budget.
- Durian is operationally familiar enough to support as the second crop.

These are product requirements and examples, not verified measurements for a particular farm.

## Oil-palm beta questions

- What is the smallest stable block/zone definition the owner already uses in conversation?
- Is age recorded as planting year, approximate age, or categorical stage?
- Which evidence proves a harvest: worker message, weighbridge slip, buyer invoice, payment, or a combination?
- Which deductions change reference price into realized price?
- How is harvest interval tracked today?
- Which fertilizer facts matter: product, dose, hectares, block, round, cost, application date, or evidence freshness?
- Which reminders are operationally safe without agronomy diagnosis?
- How should immature, productive, and replanting areas contribute to yield denominators?

## Durian beta questions

- Are trees managed by block, cultivar, age cohort, or individual tree count?
- Which stages are meaningful to the owner: growing, flowering, fruit set, harvest, recovery/off-season?
- Which observations should resurface: flower loss, fungus/leaf condition, dead trees, replacement, spray, pruning, or rainfall?
- Are harvest and sales recorded by kilograms, fruit count, grade, buyer, or mixed units?

## Evidence freshness questions

- When does missing evidence become a prompt for a site check?
- What is the difference between “not done” and “not recorded”?
- Which sources are authoritative when WhatsApp, receipt, invoice, and payment disagree?
- What corrections must remain auditable?

## Research protocol

For each operational rule:

1. state the owner decision it supports;
2. record the source and date;
3. distinguish observed fact, owner report, demo scenario, and external benchmark;
4. define required evidence and missing-data behavior;
5. test with at least one normal, stale, conflicting, and absent-evidence example;
6. record the verified result in `docs/solutions/` only after implementation evidence exists.
