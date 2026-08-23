# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

The primary user is one smallholder farm owner using an iPhone. The owner understands farm operations but does not want to maintain spreadsheets or complete complex software forms. Helpers may send source material through WhatsApp, but the owner reviews consequential facts and makes the final decision.

## Product Purpose

Sekebun turns scattered farm evidence—WhatsApp messages and screenshots, photos, receipts, invoices, letters, notes, and observations—into a trustworthy operating picture. Success means the owner can capture evidence with little effort, confirm what it means, see it update the correct farm or block, and later receive a small number of useful evidence-backed prompts.

## Positioning

Sekebun is an evidence-backed operating memory, not a generic farm dashboard or AI chatbot. It preserves the original source, lets AI propose structure, requires human confirmation for consequential records, and connects every important number or recommendation back to confirmed records and evidence.

## Operating Context

- Oil palm is the primary crop and durian is secondary.
- Rice and coffee are outside the active beta.
- Evidence often originates in WhatsApp, paper documents, the iPhone camera roll, or quick owner notes.
- Inputs may become an operation, financial record, observation, document, task, or filed-only knowledge.
- Oil-palm areas may contain blocks or zones with different planting ages, productive states, harvest cadence, costs, and decision needs.
- The target is an invited TestFlight beta by the end of August 2026, followed by feedback-driven iteration.

## Capabilities and Constraints

- Native SwiftUI app with SwiftData persistence and an iOS share extension.
- Original evidence must remain recoverable and immutable after capture.
- AI output is a proposal, never an automatically confirmed farm fact.
- Farm, block, and crop destinations must be explicit and ownership-safe.
- Dashboard metrics use confirmed records and retain provenance and freshness.
- The beta favors a few reliable oil-palm and durian workflows over broad crop support.
- Provider secrets must not ship in the external beta client; a controlled backend is required for live AI.
- Multi-user permissions, voice transcription, arbitrary generated dashboards, full accounting, and agronomy diagnosis are deferred.
- Whether the first beta exposes one farm or a multi-farm selector remains an open product decision; the data model must remain multi-farm-safe.

## Brand Commitments

- Product name: Sekebun.
- Voice: calm, exact, trustworthy, plain-language, and non-technical.
- Interface: native iPhone behavior with low cognitive overhead.
- Preserve Indonesian field evidence verbatim; translation is a separate layer.
- Avoid generic agricultural-dashboard tropes and decorative AI theatre.

## Evidence on Hand

- Current SwiftUI prototype and synthetic fixtures in `Sekebun/`.
- Existing screenshots in `docs/screenshots/`.
- Product direction in `STRATEGY.md`.
- Core flows and beta requirements in `docs/product/`.
- Current inbox/review contract in `docs/design/inbox-review.md`.
- Architecture and knowledge contracts in `docs/architecture/`.
- No real beta usage data, validated testimonials, or production farm dataset is present; future work must not fabricate them.

## Product Principles

1. Preserve evidence before interpreting it.
2. AI proposes; the owner confirms.
3. Unassigned or missing is safer than silently wrong.
4. Simple means low cognitive overhead, not missing operational detail.
5. Every displayed decision or number should explain its source and freshness.

## Accessibility & Inclusion

Support Dynamic Type, VoiceOver, Reduce Motion, system light/dark appearance, non-color status encoding, and grayscale comprehension. Use plain English UI copy while retaining source-language evidence exactly.
