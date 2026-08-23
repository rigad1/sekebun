---
title: Inbox and review screen contract
status: proposed
updated: 2026-08-09
---

# Inbox and review screen contract

## Design goal

Make routine evidence processing feel like approving a clear statement, not completing an accounting form or watching an AI demonstration.

## Capture

- Open a medium-height native sheet.
- One composer: “Describe an update…” plus photo/document and future voice affordances.
- Immediately preserve the selected source.
- Replace the five-stage overlay with one brief, truthful status such as “Reading receipt…” and a small progress indicator only when waiting is noticeable.
- Do not animate recognized fields flying into place.

## Inbox row

Each row shows:

1. source kind and thumbnail/glyph;
2. one-line suggestion;
3. destination or “Unassigned”;
4. the useful metric line;
5. state and age.

For a sale, never choose between quantity and money. Use a compact equation:

`1,850 kg × Rp2,350/kg = Rp4,347,500 · Unpaid`

Titles derive from the actual crop and record kind. Never label every sale as oil palm.

## Review information hierarchy

### What the source says

Small preview plus the exact extracted snippet. Full source opens on tap. Preserve Indonesian wording; translation is a separate layer.

### What Sekebun proposes

Plain-language result first, for example: “Oil-palm sale, 1,850 kg, payment not received.” Show provenance markers only where they help a decision:

- Source — directly observed;
- Suggested — inferred;
- Calculated — trusted arithmetic;
- Missing — needs owner input.

### Where it will go

Farm and block/zone are explicit. Crop options are filtered by farm. Unassigned is a valid temporary state but cannot update a dashboard.

### What will be saved

Show outcome cards: operation, finance, observation/note, document, and task. The owner may remove an outcome or choose file only.

## Actions

- Primary: `Confirm and save`.
- Secondary: `File only` when applicable.
- Menu: discard, report incorrect suggestion.
- Success: name the records and exact destination, with `View in farm`.

## Visual language

- Target Apple's iOS 27 Liquid Glass appearance while implementing through native iOS 26+ SwiftUI APIs and system components.
- Preserve Sekebun's dark, edge-to-edge, expressive identity. Palm green is the primary interaction tint; copper is reserved for genuine operational exceptions or durian context.
- Glass forms a floating functional layer for navigation, focused sheets, compact toolbars, context controls, and important actions. Evidence and records remain a legible content layer beneath it.
- Use `GlassEffectContainer`, native glass button styles, consistent concentric shapes, interactive glass only for controls, and system fallbacks for earlier iOS versions.
- Do not apply glass to every row, build custom blur approximations in production, or bring back glowing AI extraction theatre.
- Support Dynamic Type, VoiceOver, Reduce Motion, and grayscale comprehension.

## Review test cases

- Palm sale with kg, price/kg, total, and unpaid state.
- Durian observation with photo and uncertain block.
- Fertilizer receipt with multiple possible destinations.
- Letter that is filed only.
- Duplicate WhatsApp screenshot.
- Offline extraction failure with preserved source.
