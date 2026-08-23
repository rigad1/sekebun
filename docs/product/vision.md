---
title: Sekebun product vision
status: active
updated: 2026-08-09
---

# Product vision

Sekebun is a calm operating memory for a smallholder farm owner.

The owner should be able to send Sekebun the same messy material they already receive—WhatsApp messages, screenshots, receipts, invoices, letters, photos, and quick notes. Sekebun preserves the original, proposes what it means, asks only for decisions that matter, and then updates the correct farm or files the item for later.

The product is successful when the owner can answer three questions quickly:

1. What actually happened?
2. What needs my attention next?
3. What evidence supports this number or recommendation?

## Product character

- Palm-oil-first and operationally credible.
- Simple because cognitive load is low, not because information is absent.
- Native to iPhone conventions.
- Quiet during capture and exact during review.
- Personalized through farm/block facts and chosen priorities, not arbitrary generated layouts.
- Honest about uncertainty, staleness, and missing information.

## Core mental model

Sekebun is not a chatbot with a dashboard attached. It is an evidence-backed farm record that can converse and resurface decisions.

```mermaid
flowchart LR
    E["Raw evidence"] --> P["AI proposal"]
    P --> H["Owner decision"]
    H --> R["Confirmed record or filed knowledge"]
    R --> D["Dashboard"]
    R --> I["Insight or task"]
    D --> E
    I --> E
```

## Crop stance

Oil palm defines the first operating model: blocks with different ages, harvest cadence, fresh fruit bunch yield, realized price, deductions, fertilizer, pruning, access/site conditions, and payment state. Durian is the second supported model: tree count, age/stage, flowering/fruiting observations, spray/pruning, loss/replacement, harvest, and costs.

Rice and coffee are intentionally outside the beta. Breadth without operational understanding would make Sekebun look capable while reducing trust.
