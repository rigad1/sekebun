---
title: Additive payment state keeps sale metrics truthful
date: 2026-08-12
last_updated: 2026-08-12
category: data-model
module: Domain models, Inbox, Review
problem_type: compatibility_pattern
component: swiftdata
severity: high
tags:
  - swiftdata
  - payments
  - provenance
  - review
affected_files:
  - Sekebun/Models/DomainModels.swift
  - Sekebun/Services/EvidenceReviewPresentation.swift
  - Sekebun/Views/Inbox/InboxView.swift
  - Sekebun/Views/Review/ReviewProposalView.swift
verification:
  - TrustInvariantTests: 38 passed
  - CP4DemoFlowUITests: 5 passed
  - generic iOS Simulator build passed
---

# Additive payment state keeps sale metrics truthful

## Problem

Sale quantity, unit price, total value, and payment status were not presented as one decision-ready statement. Adding payment information also had to preserve existing SwiftData records and avoid deleting legacy persisted enum cases.

## Decision

Use an optional `PaymentState` with `unpaid`, `partiallyPaid`, and `paid` cases. Extraction may propose the state only when the source explicitly supports it; the owner can confirm or change it in Review. `Activity` copies the optional state only for sale records. A missing value remains visible as `Payment not recorded`.

The presentation layer recalculates `quantity × pricePerUnit` whenever both operands are available and shows the result with the payment state, for example:

`1,850 kg × Rp2,350/kg = Rp4,347,500 · Unpaid`

## Compatibility boundary

The new field is optional and defaulted, so older sales remain readable without inventing a payment state. This is the smallest additive strategy for the current model and keeps `SourceEvidence` immutable. No legacy crop enum case was removed and no filed-only or background-ingestion behavior was introduced.

Before external beta distribution, run an upgrade test against a copied archived V1 on-disk store. The current proof covers fresh in-memory stores and the nil/default behavior, not an archived production store migration fixture.

## Proof and prevention

- Model tests cover unpaid persistence, partial/paid labels, missing payment state, and the exact sale equation.
- UI tests cover the palm sale, non-palm title, review hierarchy, large Dynamic Type, and Reduce Motion launch path.
- Keep the equation and payment copy in `EvidenceReviewPresentation` so Inbox and Review cannot drift.
