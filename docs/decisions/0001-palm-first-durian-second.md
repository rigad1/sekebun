---
id: ADR-0001
title: Oil palm first, durian second
status: accepted
date: 2026-08-09
---

# Oil palm first, durian second

## Decision

The active beta supports oil palm as the primary crop and durian as the secondary crop. Rice and coffee are removed from normal beta UI, samples, fixtures, rules, and product claims.

Legacy rice/coffee enum values may remain readable until a tested SwiftData migration exists.

## Why

The owner has operational understanding of oil palm and durian but not enough confidence in rice/coffee operations to design credible workflows. Narrow crop scope increases trust and makes rules, zones, metrics, and review examples testable.

## Consequences

- Oil palm leads default ordering and the first TestFlight story.
- Durian proves lifecycle flexibility without generic abstraction.
- Current four-crop fixtures/tests need staged reduction.
- Extensibility is preserved in architecture, not advertised as working functionality.
