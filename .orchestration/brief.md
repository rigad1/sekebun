# Current brief

## Intent

Prepare Sekebun for an August 2026 TestFlight as a palm-oil-first, durian-second product for one smallholder farm owner.

## Confirmed direction

- Oil palm is the primary crop; durian is the secondary crop.
- Rice and coffee are outside the active beta product.
- The owner captures receipts, screenshots, WhatsApp text, notes, photos, observations, invoices, and letters.
- AI structures evidence, but the owner confirms consequential records.
- The product should be minimal, native, and decision-oriented.
- Compound Engineering v3.21.4 is installed in the Codex profile; it becomes available after a Codex restart/new task.

## Repository facts

- The app uses SwiftUI, SwiftData, and an iOS share extension.
- `SourceEvidence -> ExtractionDraft -> Activity` already provides an immutable-evidence and idempotent-confirmation spine.
- Capture and share import currently default to the first farm.
- Confirmation currently does not prove that the selected crop belongs to the selected farm.
- `Crop.blockLabel` is free text; there is no stable block/zone model.
- The current seed and visible UI contain oil palm, durian, coffee, and rice.
- The current review UI is a dense generic form, and the extraction overlay runs five visual stages.

## Constraints

- Preserve existing local data until a tested SwiftData migration exists.
- Keep one writer in a worktree.
- Do not commit real farm evidence or secrets.
- Ten hours per week after the initial foundation work.
- TestFlight reliability has priority over feature breadth.

## Explicit assumptions to validate

- The first external beta can be single-owner and single-account.
- Blocks/zones are required for oil palm before yield and cost comparisons are trustworthy.
- Palm operational reminders should initially be rule-backed, not open-ended agronomy advice.
- A controlled backend is required before external testers use live OpenAI extraction.

## Non-goals

- Rice and coffee workflows.
- Autonomous writes.
- Generic document-management features with no farm decision value.
- A large widget marketplace for the first TestFlight.
