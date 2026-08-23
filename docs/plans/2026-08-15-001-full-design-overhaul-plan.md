---
title: Sekebun full design overhaul — "The Field Ledger"
status: implemented
updated: 2026-08-15
supersedes: DESIGN.md (rewritten from this plan on 2026-08-15)
---

> **Shipped 2026-08-15.** All six phases are implemented. `DESIGN.md` is now the
> canonical description of the built system; this document is retained as the audit
> and rationale behind it. Verification: 43 unit tests and 8 UI tests passing, light
> and dark checked on an iPhone 17 Pro simulator running iOS 27.
>
> Two defects were found and fixed during the build that the plan had not predicted:
> `SekebunFormatters.moneyExact` produced ungrouped digits because POSIX carries no
> grouping separator, and an `accessibilityIdentifier` on the decision-stack container
> propagated onto every child element, so each row reported the container's identifier
> to VoiceOver.

# Sekebun design overhaul plan

Minimalistic, information-dense, calm. The app has three jobs and the design should make each one physically obvious:

- **Inbox = input.** Evidence enters, gets a decision, and is filed into a legible ledger.
- **Farm = output.** The confirmed picture of each crop: money, field, records.
- **Today = summary.** One glance across the whole farm: what needs a decision, how the money is moving.
- **Chat = query.** Ask the ledger a question; get a short grounded answer.

The current build already has the right bones (trust model, provenance, native controls). What it lacks is one disciplined visual system. This plan is that system, down to points, weights, and hex values.

---

## Part 1 — Audit: what is on screen today

### 1.1 System-level inventory

**Color.** `SekebunVisualLanguage` defines accent/heroGreen/heroGreenDeep/ink/canvas/surface — but the codebase bypasses it constantly:

- Raw `Color.green` in ~14 places: chat send button, confirm button tint (`ReviewProposalView`), "Confirmed" pills (`TodayView`, `CropDetailView`), cashflow bars, capture links, chat grounding pill.
- Raw `.orange` doing three unrelated jobs: durian identity color, `pending`/`failed`/`duplicate` inbox status, warning severity, unpaid callout in Monthly review.
- Severity tints are raw `.red/.orange/.blue` (`TodayView` private extension).
- Durian cost chart introduces `.green/.blue/.orange/.purple` — a fourth ad-hoc palette.

**Result:** green means five different things; orange means "durian" *and* "problem". The user's instinct that it's "inconsistent here and there" is correct and this is the single biggest cause.

**Backgrounds.** Three different canvases across four tabs: Today/Farm use `systemGroupedBackground`, CropDetail/Chat/MonthlyReview use `systemBackground`, Inbox uses an inset-grouped `List`. Switching tabs visibly shifts the canvas tone.

**Corner radii.** Eleven radii in use: 28, 24, 23, 22, 20, 18, 16, 14, 12, 10, 9. DESIGN.md promises four.

**Typography.** `SekebunTypography` defines 7 roles; views frequently bypass it (`.headline` section titles in CropDetail vs `title3` in Today; ad-hoc `.subheadline.weight(.semibold)` row titles; `.caption` vs `footnote` provenance).

**Number formats.** Four incompatible money renderings: `Rp 863.95M` (`rupiah`), `Rp4,3M` (`compactRupiah`), `Rp126,000,000` (EvidenceReviewPresentation, en_US grouping), `Rp4.347.500` (RulesEngine, id_ID grouping). Weights mix `45t`, `45.000 kg` (fixture text), `1,840 kg`.

**Icons.** The Farm tab uses `tree.fill` — the same glyph as the durian crop. Sawit is a generic `leaf.fill`.

**Copy.** Trust reassurance is repeated 3–5× per screen ("Farm records update only after you review…", "Source stays attached and unchanged", "AI suggests. You review every field…", "From confirmed farm records", per-message "AI-assisted · from confirmed farm records"). Each instance is individually good; together they are the "bloat" the user senses. Demo noise leaks everywhere: `[DATA DEMO SINTETIS CP8]` prefixes in evidence rows, farm named "Kebun Keluarga — Demo Region" rendered in full in three headers plus the toolbar.

### 1.2 Screen-level findings

**Shell/toolbar.** Farm, Inbox, Chat carry a principal farm-menu ("Kebun Keluarga — Demo Region") plus a settings gear plus a `+` in a shared capsule; Today carries none of it, so chrome appears/disappears as you switch tabs. The farm name is duplicated on the Farm tab three times (toolbar, page header, crop-card context).

**Today.** The 230pt green gradient hero shows exactly one attention item; "More to review" then shows `attentionActions.dropFirst()` — the same list minus one, in a different visual language 2 sections lower. That's the clash the user identified: one dataset split across two competing components. Quick-action tiles duplicate toolbar capture; Monthly review is reachable twice on the same screen.

**Farm.** Good card concept, but: farm header duplicates toolbar; season band repeats per card *and* on Today; the "Next" row hardcodes copy from `CropType.nextAction` (static per crop type, not data); revenue card shows `Rp 863.95M` in the odd two-decimal format.

**Crop detail (sawit).** "Log harvest" / "Mark sale paid" are *input* verbs sitting at the top of an *output* screen — exactly the user's complaint. KPI labels "Costs + due" / "After due" are ledger jargon; `470%`/`47%` deltas read as alarms. The question-led chart titles ("Is the farm paying?", "What does rain do to us?") are genuinely good and worth keeping. Background diverges from Farm tab canvas.

**Inbox.** One flat chronological list: 1 decision item + 90 "Recently resolved" rows with no grouping by kind, month, or crop; no totals; no way to answer "what did we spend on inputs this month?" from the place where all of that data lives. Status color for pending/failed/duplicate is the same orange as durian.

**Chat.** Custom in-body header (title + subtitle + grounding pill) on top of nav chrome; empty state has brand icon + two paragraphs + three buttons; every assistant message carries a caption line and a "Show recent context" disclosure. Bubbles cap at 300pt. The information architecture is fine; the surface is over-explained.

**Review proposal.** The four-question structure (source → proposal → destination → outcome) is right. But it presents ~10 always-editable form fields regardless of confidence, three explanatory captions, and inline field metadata ("Quantity · Observed") that muddies the labels.

---

## Part 2 — Design direction: The Field Ledger

One idea disciplines everything: **Sekebun is a well-kept ledger, not a dashboard.** A ledger is minimal (nothing decorative), dense (every line carries a fact), and trustworthy (every number traceable). Dark-first, hairline-ruled, monospaced numerals, one green.

**Principles (the test for every screen):**

1. **One green, one meaning.** Green = Sekebun/confirmed/positive. It never decorates.
2. **Color is a signal, not a skin.** Only two signal states get color: *urgent* (red) and *identity* (crop hue). Everything else is ink at opacities.
3. **Rules over cards.** Density comes from hairline-separated rows, not floating cards. Cards are reserved for the 2–3 tappable objects per screen that deserve elevation.
4. **Numbers are the interface.** Every metric: monospaced digits, one format per unit, unit always attached, freshness always adjacent.
5. **Say trust once.** Provenance is a compact, repeated *mark* (✓ + count + date), not a repeated *sentence*.
6. **Input verbs live in Capture; output surfaces only observe.** The only verbs on Farm/Today are navigation and one contextual exception: resolving an attention item.

---

## Part 3 — Token system

Replace the body of `SekebunVisualLanguage.swift` with exactly these tokens. Anything not listed here does not ship.

### 3.1 Color

| Token | Light | Dark | Use |
|---|---|---|---|
| `accent` | `#058C3B` | `#2ED166` | Sekebun identity, tab selection, links, confirmed marks, primary buttons |
| `accentDeep` | `#03612A` | `#0A612E` | Pressed states, the attention card spine, accent on accent |
| `accentWash` | `accent @ 10%` | `accent @ 14%` | Glyph wells, selected chips, confirmed-pill fill |
| `ink` | `#0A0F14` | `#F2F4F1` | Primary text (use `.primary` in practice) |
| `signal` | `#D0342C` | `#F26257` | Urgent only: unpaid money, overdue action. Never for durian, never for "pending" |
| `durian` | `#B57A1E` | `#E0A33E` | Durian identity only (glyphs, season band, chart series). Never status |
| `canvas` | `systemBackground` | `systemBackground` | Every tab, every push — one canvas |
| `surface` | `secondarySystemBackground` | `secondarySystemBackground` | Cards, input fields, sheets |
| `surfaceSunken` | `tertiarySystemBackground` | `tertiarySystemBackground` | KPI tiles inside cards |
| `rule` | `separator @ 55%` | `separator @ 55%` | All hairlines, 0.5pt |

Deleted: `heroGreen`, `heroGreenDeep` (the gradient hero dies), `actionEmphasis` (ink-black tiles), all raw `Color.green/.orange/.red/.blue/.purple` call sites. Non-urgent statuses (pending, stale, low-confidence, duplicate) render in `.secondary` ink with a distinguishing SF Symbol — no color.

Chart series (only palette allowed in charts): revenue `accent`, costs `ink @ 35%`, net line `ink`, rain/shade band `ink @ 8%`, durian series `durian`. The four-color durian cost chart becomes `durian` at 100/70/45/25% opacity with pattern-distinct legend glyphs.

### 3.2 Typography

San Francisco, Dynamic Type styles only. Extend `SekebunTypography` to exactly ten roles; delete every inline `.font(.headline)`-style call.

| Role | Style | Use |
|---|---|---|
| `screenTitle` | `.title` bold | Large nav titles |
| `sectionLabel` | `.footnote` semibold, **uppercase, tracking 0.6** | Section headers ("NEEDS DECISION", "CASHFLOW") — the ledger column-header look; replaces title3 headers, buys back ~8pt per section |
| `metricHero` | `.largeTitle` bold, monospacedDigit | The one lead number on a screen |
| `metric` | `.title3` semibold, monospacedDigit | Card/tile values |
| `rowTitle` | `.subheadline` semibold | Row titles (down from `.body` — density) |
| `body` | `.subheadline` | Supporting copy, chat text |
| `data` | `.footnote` monospacedDigit | Inline quantities, equations, dates |
| `caption` | `.caption` | Secondary row context |
| `provenance` | `.caption2` medium | ✓ marks, freshness, counts |
| `chip` | `.caption` semibold | Pills, chips, badges |

Rule: any glyph that renders a digit gets `monospacedDigit()`. No exceptions.

### 3.3 Spacing, shape, elevation

- **Spacing scale:** 4 / 8 / 12 / 16 / 24. Screen inset 16pt. Section gap 24pt. Intra-card padding 12pt (down from 14–20 — this is where density comes from). Row height minimum 44pt tap target with 6pt vertical padding.
- **Radii — four values only:** `pill` capsule; `element` 10pt (glyph wells, thumbnails, inputs); `card` 16pt (all cards, tiles, chat bubbles); `sheet` 24pt (sheets, the attention card). Continuous corners everywhere.
- **Elevation:** cards get `rule` 0.5pt border only — **no shadows** on the dark canvas (shadows are invisible on black and muddy in light). Light mode relies on the same border + surface tone. Delete `softShadow`.
- **Hairlines:** `Divider().overlay(rule)` inset to text leading (not to zero, not to 48 — one inset: 16pt + glyph column when present).

### 3.4 Iconography

SF Symbols, `.medium` weight, monochrome. **Never emoji, never mixed icon sets, never colored accent rails as markers.** Fixed vocabulary:

- Tabs: Today `circle.grid.2x1` → use `sun.max` (keep), Farm `leaf` (not tree — frees tree for durian), Inbox `tray`, Chat `bubble.left.and.text.bubble.right`.
- Crops: sawit `leaf.fill` (green), durian `tree.fill` (durian gold).
- Records: sale `banknote`, harvest `basket`, cost `cart`, fertilize `drop`, spray `sprinkler.and.droplets`, trim `scissors`, transfer `arrow.left.arrow.right`, observation `eye`, document `doc.text`, filed `archivebox`.
- Marks: confirmed `checkmark.seal.fill` (accent), decision needed `circle.dashed` (secondary), urgent `exclamationmark.circle.fill` (signal), stale `clock` (secondary), duplicate `doc.on.doc` (secondary).

### 3.5 Motion

Keep `SekebunMotionPolicy` unchanged (it is the best-engineered part of the design system). Additions: numeric changes use `.contentTransition(.numericText())`; the confirmation cascade (already built) remains the only celebratory motion; delete the season-band `scaleEffect` pulse in favor of the existing brightness lift only.

### 3.6 Formatting standards (one implementation, `SekebunFormatters`)

- **Money:** `Rp126.0M` ≥ 1M (one decimal, trim `.0`), `Rp640k` ≥ 1k, `Rp850` below. Negative: `−Rp4.3M`. Full form only inside record sheets: `Rp4,347,500`. Delete the two-decimal `Rp 863.95M` style and the space after Rp.
- **Weight:** `45.0 t` ≥ 1t, `1,840 kg` below. English grouping in chrome; Indonesian evidence text stays verbatim.
- **Dates:** `18 Jul` current year, `18 Jul '25` otherwise. Freshness: `2h` / `3d` / `19d` rendered as `✓ 19d` provenance marks; ≥ crop freshness limit appends `clock` icon.
- **Sale equation (keep, it's excellent):** `1,850 kg × Rp2,350 = Rp4.35M · Unpaid`.

---

## Part 4 — Shell and navigation (native iOS 26, Liquid Glass)

Compile against the iOS 26 SDK and let the system do the heavy lifting. **Glass floats, content sits:** Liquid Glass is reserved for the control layer — nav bar, tab bar, toolbar buttons, the capture control. Records, charts, and evidence stay on solid canvas. Glass on content is noise; glass on controls is orientation.

**Adopt:**

- System Liquid Glass nav + inset capsule tab bar (free with the iOS 26 SDK); content scrolls edge-to-edge under the glass.
- `tabViewBottomAccessory` holds the **Capture** control — a floating glass circle beside the tab capsule. Capture is the app's one global verb; it earns the accessory slot.
- Toolbar, all four tabs, no exceptions — exactly two glass controls trailing: **farm chip** (30pt monogram circle on `accentWash`; menu holds farm list with checkmark, "No active farm", divider, Settings) and **Capture**. Leading: nothing; the large title owns the line.
- `GlassEffectContainer` to morph Capture into its sheet; `ConcentricRectangle` for corner-hugging cards.
- Reduced Transparency falls back to the system opaque material; Reduce Motion is already handled by `SekebunMotionPolicy`.

**Refuse:** glass on content surfaces; the principal farm-name menu pill; the standalone gear (moves into the farm menu); colored accent rails; gradient heroes; custom nav bars; non-system materials; a fifth tab.

Farm name renders **once per screen maximum**, in content, never in chrome. Demo farms render as `Kebun Keluarga` + a small `DEMO` chip (`chip` type on `surfaceSunken`), and `[DATA DEMO SINTETIS CP8]` prefixes are stripped at presentation time.

Tab bar: Today `sun.max` / Farm `leaf` / Inbox `tray` (+ badge = decision count) / Chat.

---

## Part 5 — Screen specifications

### 5.1 Today — the farm at a glance

Order: identity → decisions → pulse → seasons → cashflow → ledger preview. Vertical rhythm 24pt, inset 16pt.

1. **Identity row** (no card): greeting `caption` secondary, farm name `screenTitle` + DEMO chip, date `caption` secondary. 44pt total. No avatar (the toolbar chip is the avatar now).

2. **Decision stack** — *replaces both the green hero and "More to review"; one component, one dataset.* A `sheet`-radius (24pt) card on plain `surface` — no spine, no rail, no gradient; urgency is carried by content (the `signal`-colored amount and glyph), never by decoration:
   - Header row: `circle.dashed` + "NEEDS ATTENTION" `sectionLabel` + count badge (`chip` on `accentWash`).
   - **Lead item** (the old hero, demoted to a row that leads): title `title3` bold, max 2 lines — e.g. "Collect Rp4.35M — oil palm sale unpaid" with the amount in `signal`; context `caption` secondary "Field Coordinator · 18 Jul · ✓ confirmed record". If the lead is a receivable, it carries the inline `Mark paid` ghost chip (accent border) — the one permitted action, because it resolves the item in place.
   - Up to 2 more items as dense rows: 26pt glyph well (`element` radius, secondary ink symbol — `drop` for fertilizer, `clock` for stale evidence), `rowTitle`, `caption` context, chevron. Hairline-separated.
   - Footer: "All N items" `provenance` accent — expands the card in place (`disclosure` motion role), not a sheet.
   - Zero state: card collapses to a 52pt band: `checkmark.seal.fill` accent + "Records current · last evidence 2h" — no gradient, no 230pt spend.
   - Row tap = its destination (crop detail, review screen).

3. **Pulse strip** — one 64pt row, three equal stats, hairline-divided, on `surface` card 16pt: `Net · Aug  +Rp56.8M` / `Unpaid  Rp4.35M` (signal if > 0) / `Evidence  ✓ 2h`. Labels `provenance` secondary above `metric` values. This is the information-dense heartbeat the user wants; it replaces the Capture/Monthly-review tile grid entirely (Capture lives in the toolbar; Monthly review lives in Cashflow).

4. **Seasons** — keep, compressed: `sectionLabel` header, per-crop rows 32pt (glyph 16pt, name `caption` semibold, phase label trailing `caption` secondary), band height 8pt. **Fix the sawit band:** year-round solid green carries zero information — replace with a 26-segment cycle strip (one segment per ~10-day harvest cycle), past cycles `accent @ 25%`, current cycle `accent` with the Now marker, label "next cycle 11d" in `data`. Durian keeps the phase band in `durian`. Legend: single line `caption2`, or drop when both crops are labeled inline.

5. **Cashflow** — keep the chart, tighten: header `sectionLabel` + month trailing `data` accent; metric row reuses the Pulse tile pattern (Revenue/Costs/Net) driven by chart selection; chart height 120pt; bars `accent`, costs `ink @ 35%`, net `ink` line; y-axis labels `data`. Footer link "Monthly review →" `provenance` accent (the only entry point besides nothing — the Today tile is gone). Delete the insight sentence when it merely restates the Net number.

6. **Ledger preview** — replaces "Recent evidence": header `sectionLabel` "LEDGER" + "Open inbox →". Three latest confirmed records as ledger lines (see 5.3 row spec). Confirmed state is a `checkmark.seal.fill` glyph, not a pill — saves 60pt of pill chrome per screen.

### 5.2 Farm — the output observatory

- Header: farm name `screenTitle` (only place it appears), location `caption` secondary — only when not already in the name.
- **Crop cards**, 16pt radius, 12pt padding, ~150pt tall (down from ~210):
  - Row 1: glyph well 32pt (`element` radius, crop-color wash), crop name `rowTitle`, block `caption` secondary; trailing stage chip (`chip` on crop-color wash).
  - Row 2: hero stat `metric` + label `caption` secondary; trailing 12-month **sparkline** (36×80pt, crop color) of net or harvest — replaces the per-card season band (seasons already live on Today; duplication removed).
  - Row 3 (hairline above): `Next` action from *rules engine attention items* — not the hardcoded `CropType.nextAction` string — `caption`, chevron; freshness mark `✓ 19d` trailing.
  - Card background: flat `surface`, no tinted gradient mask, no shadow.
- Zero/no-farm state unchanged in structure.

### 5.3 Inbox — the input ledger

The inbox becomes two-layered: **triage first, library second.** Custom `ScrollView` on `canvas` (drop the inset-grouped List).

1. **Decision queue** (only when non-empty): `sectionLabel` "NEEDS YOUR DECISION · N". Each item a 16pt-radius `surface` card, 12pt padding: 44pt source thumbnail (`element` radius; image preview or kind glyph on `accentWash`), title `rowTitle` ("Oil palm harvest report"), equation/quantity line `data` semibold, context `caption` secondary ("Field Coordinator · 18 Jul"), trailing `circle.dashed`. Failed/duplicate items sit here too with `exclamationmark.triangle`/`doc.on.doc` glyphs in `.secondary` — not orange. The trust footer sentence appears once, under this section only, `caption2` tertiary.

2. **Folders** — the user's ask, verbatim: a 2-column grid of six compact folder tiles (16pt radius, 76pt tall): glyph + kind name `rowTitle` + this-month rollup in `data` secondary + count chip trailing:
   - `Sales — Rp130.3M · 3` (banknote)
   - `Harvests — 46.9 t · 4` (basket)
   - `Costs — Rp13.5M · 5` (cart; aggregates buyInput/fertilize/spray/trim)
   - `Observations — 6` (eye)
   - `Transfers — 2` (arrows)
   - `Filed — 3` (archivebox; file-only evidence + duplicates)
   Tap → filtered ledger list for that kind, grouped by month with month-total section footers ("JULY — Rp130.3M"). This makes the inbox answer "what kind of inputs have we saved?" structurally.

3. **Recent** — last ~10 resolved items across kinds as flat ledger lines: kind glyph (20pt, secondary), title `rowTitle`, amount `data` trailing, date `provenance`, `checkmark.seal.fill` accent. 52pt rows, hairline-separated. No 90-row dump.

### 5.4 Crop detail — instruments only

- Remove the "Log harvest" / "Mark sale paid" quick-action row (input verbs). Capture with crop prefill moves to the toolbar `+` (which, pushed from a crop, pre-selects that crop — plumbing already exists via `CapturePrefill`).
- Stage header: flatten to the Farm-card pattern (glyph well, block label `rowTitle`, farm `caption`, stage chip). Next-action line stays but is sourced from rules-engine items; if it's a receivable, the inline `Mark paid` ghost button appears here (same exception as Today).
- **Section order (sawit):** THIS MONTH (KPI grid) → MONEY → FIELD → RECORDS, each under a `sectionLabel`.
  - KPI grid: 2×2 tiles on `surfaceSunken`, 10pt radius, 10pt padding: label `provenance` secondary, value `metric`, delta `provenance` (favorable = accent, unfavorable = secondary — never red for cost variance; `signal` is reserved for unpaid/overdue). Rename: "Costs + due" → **"Committed"**, "After due" → **"Net after"**. Cap displayed deltas: `>±200%` renders as `new` to kill the meaningless "470%".
  - Money module: keep question-led titles ("Is the farm paying?") — this pattern is a keeper. Chart 160pt, series per token spec, season band 8pt mini above.
  - Rain module: keep, shade band `ink @ 8%`.
  - Durian: journey line, cost chart (single-hue opacity ramp), investment tiles — structure kept, tokens applied.
- **Records:** ledger-line rows (5.3 spec) with crop-colored glyphs; row tap → record sheet (unchanged).
- Canvas: `canvas` token — same as every other screen.

### 5.5 Chat — quiet surface

- **Chrome:** plain inline nav title "Chat". Delete the in-body header block (title, subtitle, grounding pill).
- **Empty state:** brand icon 40pt, "Ask about your farm" `rowTitle`, one line `caption` secondary ("Answers use your confirmed records — last 2 months"), then the three suggestion rows (keep; 14pt padding, `card` radius, `surface`). Nothing else.
- **Messages:**
  - User: `accentWash` bubble, `card` radius, trailing-aligned, max 78% width, `body` text.
  - Assistant: **no bubble.** Full-width text block with a 2pt `accent` rule on the leading edge, 12pt indent, `body` text. Reads as ledger annotation, not chat froth; buys ~40pt width for dense answers.
  - Provenance: one `provenance` line under assistant text — `✓ 14 records · on-device` or `✓ 14 records · AI` — tappable, opens a records sheet (replaces the inline "Show recent context" expander and its list).
- Suggestion chips after first exchange: keep, `chip` type, `surface` capsules.
- Input bar: field on `surface`, `element` radius (10pt, not 18/23 double-rounding); send button 30pt `accent` circle with white arrow; whole bar sits directly on `canvas` with a top hairline — no material capsule around a capsule.

### 5.6 Capture & Review — the input gate

Keep both flows' logic and safety untouched. Presentation changes only:

- Capture form: merge the two trust captions into one line under the submit area: `lock.fill` "Original evidence is preserved; you confirm before anything is saved." Demo section stays (dev builds only).
- Review proposal: keep the four-question order. Collapse field metadata out of labels: plain labels ("Quantity", "Price/unit"); observed-vs-inferred is a per-field trailing mark — `eye` (observed) / `sparkles` (inferred) in `.tertiary`, with a one-line legend under the section. High-confidence proposals show a **summary card first** (title + sale equation + destination in `data`) with fields beneath it; the owner edits only what's wrong, which is the flow the strategy doc promised.
- Confirm bar: `accent` tint (not raw green), full-width, unchanged behavior.

### 5.7 Monthly review

Apply tokens (sectionLabels, ledger rows, KPI tiles); structure already matches the ledger direction. Net metric: favorable accent / negative `signal`.

---

## Part 6 — Copy standards

**Vocabulary (five nouns, used exactly):** *Evidence* (the original artifact) · *Proposal* (AI's reading) · *Record* (confirmed fact) · *Decision* (what the inbox queue holds) · *Ledger* (the body of records).

- Statuses: `Ready to review` → **Needs decision**; `Saved` → **Recorded**; `Failed` → **Couldn't read**; keep Duplicate, Filed.
- Trust copy budget: **one trust sentence per screen maximum**; everywhere else the ✓-mark pattern (`✓ 14 records · 27 Jul`) carries provenance. First-run onboarding (future) owns the full trust explanation.
- Titles say the fact, not the category: "45.0 t harvested · 24 Jul" beats "Harvest · Oil palm · Field Coordinator · 24 Jul" as the loud line; the actor moves to `caption`.
- Ban list: "theatre" phrases ("Reading…" stays — it's truthful), "Demo suggestion" label (→ small `DEMO` chip), any sentence that restates an adjacent number.

---

## Part 7 — Implementation phases

Each phase compiles, passes `TrustInvariantTests` + UI tests, and is demoable.

1. **Tokens & shell** — rewrite `SekebunVisualLanguage` + `SekebunTypography` + `SekebunFormatters` to Part 3; move the project to the iOS 26 SDK and adopt the system glass chrome (Part 4); new `ShellToolbar` (farm chip + capture, `tabViewBottomAccessory`); one canvas everywhere; strip demo prefixes at presentation (`CropPresentation`/`EvidenceReviewPresentation`). *Touches: project.yml, Components/, Shell/, Kebun/CropPresentation.swift.*
2. **Today** — Decision stack (merge hero + More-to-review), Pulse strip, sawit cycle band, cashflow/ledger-preview tightening. *Touches: Today/, Components/SeasonBandView.swift.*
3. **Inbox** — decision queue cards, folder grid + filtered ledger lists, recent lines. New `LedgerRow`, `FolderTile`, `EvidenceKindFilter` (pure presentation over existing queries). *Touches: Inbox/, new Components.*
4. **Farm & crop detail** — card compression + sparkline, quick-action removal, KPI renames, chart token pass. *Touches: Kebun/.*
5. **Chat & capture/review** — chrome removal, rule-line assistant messages, provenance sheet, review-field marks. *Touches: Chat/, Capture/, Review/.*
6. **Sweep** — copy pass per Part 6, accessibility audit (Dynamic Type XL on the Pulse strip and folder grid, VoiceOver labels for the ✓-marks, grayscale check of signal/durian distinction), light-mode QA, DESIGN.md rewritten from this plan.

**Explicit non-goals:** no navigation-structure changes (4 tabs stay), no data-model changes, no new features beyond presentation-layer grouping, no custom fonts, no departure from `SekebunMotionPolicy`.
