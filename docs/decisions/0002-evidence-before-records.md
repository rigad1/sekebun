---
id: ADR-0002
title: Evidence before records
status: accepted
date: 2026-08-09
---

# Evidence before records

## Decision

Every input is preserved as immutable source evidence before extraction. Extraction creates an untrusted proposal. The owner then confirms one or more records, files the evidence only, or discards the proposal. Not every input becomes an activity.

## Why

Receipts, invoices, letters, WhatsApp messages, notes, and observations have different meanings. Forcing them into one activity model creates fake records, a cluttered review form, and weak provenance.

## Consequences

- Source modality and business outcome are separate.
- One source may support several records.
- Filed-only is a first-class outcome.
- Dashboards read confirmed records only.
- Insights remain derived and link to their source records.
- The current `SourceEvidence` and idempotent confirmation behavior are retained as the migration spine.
