---
title: Evidence and knowledge model
status: target
updated: 2026-08-09
---

# Evidence and knowledge model

Sekebun manages evidence for farm decisions, not knowledge in the abstract.

## Modalities

| Input | What it is | Likely outcomes |
| --- | --- | --- |
| Receipt | Proof of a purchase/payment | expense, input purchase, file only |
| Invoice | Claim for payment | payable/receivable, financial record, task, file only |
| Letter/agreement | General document | filed knowledge, task/decision, optional farm/block tag |
| WhatsApp screenshot/text | Communication evidence | operation, sale/payment, observation, task, file only |
| Owner note | Owner-authored knowledge | observation, task/decision, file only |
| Field photo | Visual evidence | observation, site check, linked support |
| Field observation | An occurred condition | observation/activity, risk, follow-up |
| Voice, later | Spoken evidence | transcript plus any outcomes above |

Modality describes the source, not the business meaning. One WhatsApp screenshot can support both a harvest activity and an unpaid sale.

## Layers

### 1. Source evidence

Immutable capture facts: source kind, channel, raw text/bytes, sender/author when known, captured/received time, filename, MIME type, language, hash, and synthetic flag. Evidence can exist without a confirmed record.

### 2. Extraction proposal

Versioned model output containing candidate destination and zero or more proposed outcomes. Store schema, model, prompt version, raw envelope, missing fields, warnings, and field-level origin:

- observed: literally present in evidence;
- inferred: interpreted from context;
- calculated: recomputed by trusted code;
- user supplied: entered during review.

### 3. Confirmed records

- `Activity`: operational fact such as harvest, fertilize, prune, spray, site check, or transfer.
- `FinancialRecord`: expense/revenue/transfer with gross, deductions, net, counterparty, and payment state.
- `Observation`: condition or note that does not imply work occurred.
- `DocumentRecord`: consciously filed invoice, letter, agreement, or reference.
- `TaskDecision`: due action, unresolved question, or recorded choice.

The first migration may retain observation inside `Activity` and use a filed-only state before adding every target table.

### 4. Derived insight

A recomputable suggestion or resurfaced fact with type, reason, generated/expiry time, rule/model version, status, and source record IDs. It never replaces evidence or confirmed records.

## Lifecycle

```text
queued -> imported -> extracting -> needs review
                                  ├-> saved
                                  ├-> filed only
                                  ├-> duplicate suspected
                                  ├-> discarded
                                  └-> failed/retryable
```

Every state is visible. Failure never deletes the source.

## Retrieval

Primary filters: farm, block/zone, crop, occurred/captured/received date, source modality, record status, sender/counterparty.

Secondary tags: harvest, fertilizer, pruning, spray, purchase, sale, payment, unpaid, condition/risk, crop stage, and document class.

Search results should show why an item matched and whether it is source evidence, a proposal, a confirmed fact, or a derived insight.

## Review actions

The owner can save an operation, save finance, save a note/observation, create a task, file only, or discard. Confirmation is one transaction. The result names every created record and its destination.

## Beta acceptance checks

- A document can end as filed only without a fabricated activity.
- One source can create an operation plus finance.
- Every confirmed metric opens source evidence.
- Duplicate hashes are surfaced, not silently imported twice.
- An unassigned item stays discoverable.
- Wrong-farm destinations are rejected in model code.
