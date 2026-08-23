---
title: Trustworthy motion follows committed state
date: 2026-08-12
last_updated: 2026-08-12
category: architecture-patterns
module: Capture Review and Confirmation
problem_type: architecture_pattern
component: swiftui_state
severity: high
applies_when:
  - Processing feedback represents asynchronous extraction
  - Confirmation changes persisted section membership
  - Delayed feedback can outlive a farm or view change
tags:
  - swiftui
  - motion
  - accessibility
  - persistence
  - farm-routing
---

# Trustworthy motion follows committed state

## Context

Sekebun previously held fast extraction behind a five-stage animation and kept a confirmed draft visually Pending until a delayed notification released it. Both patterns made choreography more authoritative than real work or persisted status.

## Guidance

- Persist immutable source evidence before extraction. Reveal one neutral indeterminate status only after a noticeable-wait threshold, and cancel the reveal when the result arrives.
- Never impose a minimum animation duration on a ready result. Fast work should hand off immediately.
- Derive Inbox membership only from `ExtractionDraft.status`. A stable draft ID can receive a transient highlight after commit, but animation state must not override classification.
- Emit semantic receipt events only after a newly successful confirmation. An idempotent persistence API is not enough by itself; the feedback boundary must also suppress replay.
- Carry the initiating farm ID through every delayed presentation. Revalidate immediately before showing or changing transient UI, cancel tasks on farm change or disappearance, and clear any existing highlight or receipt.
- Roll back a failed multi-model save before inserting a fallback record. Otherwise the fallback save can persist both the failed proposal set and the fallback.
- Keep production and UI-test presentation timings in one injected value. Shorten only presentation waits in tests, preserving causal order and leaving production work latency unchanged.
- Reduce Motion changes presentation, never meaning. Use immediate state, opacity, or a static highlight while retaining truthful status and destination text.

## Verification pattern

Cover the policy and business endpoints separately:

- Unit tests: fast extraction skips status; slow extraction reveals once; timeout reaches fallback; confirmation emits one event; a changed farm rejects delayed presentation; every activity receipt names its exact destination.
- UI tests: source remains visible in Review; confirmation reaches the exact receipt; the same persisted draft ID moves from Pending to Confirmed.
- Manual Simulator evidence: normal and Reduce Motion, VoiceOver focus, accessibility text sizes, appearance, interruption, and rapid repeated input.

The timeout race uses structured concurrency, so the injected extractor must cooperate with task cancellation. Production `URLSession` does; any future extractor adapter must preserve that contract or move timeout ownership to a cancellable underlying operation.

## Related

- `docs/plans/2026-08-11-001-feat-trustworthy-motion-system-plan.md`
- `docs/solutions/2026-08-09-cross-farm-confirmation-guard.md`
- `Sekebun/Views/Components/SekebunMotion.swift`
- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Inbox/InboxView.swift`
