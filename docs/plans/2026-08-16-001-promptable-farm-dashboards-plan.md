---
title: Promptable farms and composable dashboards
status: implemented
created: 2026-08-16
implemented: 2026-08-16
learnings: docs/solutions/2026-08-16-promptable-dashboards-learnings.md
depends-on:
  - DESIGN.md
  - PRODUCT.md
  - STRATEGY.md
  - docs/architecture/data-model.md
---

# Promptable farms and composable dashboards

This document specifies how Sekebun becomes **promptable**: the owner describes a
farm — or a need — in their own words, and Sekebun proposes a farm structure and a
dashboard composed from a curated module library. The owner reviews and confirms,
exactly the way they already confirm an extraction proposal. It is written to be
implemented by a fresh session with no other context beyond this repo.

## 0. The one governing idea

Sekebun already has one trust arc, and it is the entire product:

> **uncertainty → evidence → proposal → confirmation → trust**

Everything in this plan is that same arc applied to two new kinds of evidence:

| Evidence | Proposal | Confirmed artifact |
|---|---|---|
| A WhatsApp message (today) | `ExtractionDraft` | `Activity` |
| **A prompt describing a farm** | `FarmScaffoldProposal` | `Farm` + `Crop`s + `Block`s + baseline records + a `Program` |
| **A prompt describing a need** | `DashboardProposal` | A `DashboardSpec` (a composition of library modules) |

Three consequences that resolve every hard question below:

1. **The AI never generates UI.** It selects, configures, and orders modules from a
   hand-designed catalog. "Arbitrary AI-generated dashboard layouts" stays a
   non-goal (STRATEGY.md); "dashboards composed from a small library of crop- and
   stage-aware modules" (pillar 2) is exactly what the prompt compiles into.
2. **Dashboards are lenses, not silos.** Every module binds to a named query over
   the confirmed ledger. A replanting dashboard created in year 3 reads the same
   `Activity` rows the revenue card has been reading since year 1. Deleting or
   re-prompting a dashboard never touches data.
3. **What the prompt can't know becomes a question, not a guess.** A scaffold or
   dashboard proposal carries explicit `dataGaps`. Gaps render as guided capture
   cards; the owner's answers become owner-stated baseline records with
   provenance, and the modules light up as the gaps close. Unassigned or missing
   stays safer than silently wrong.

## 1. The two scenarios this must serve (acceptance narratives)

These are the owner's own scenarios. They are the acceptance tests for the whole
feature; every design decision below should be checked against them.

### 1a. Oil palm — replanting program

> "We're replanting the palm farm. 50 hectares zoned into 5 blocks of 10 ha
> (A–E). Right now we're clearing. I want to see clearing progress and clearing
> cost per block. Over the next 4 years I'll replant block by block while the old
> trees in the other blocks keep producing — that income funds the clearing."

What Sekebun must propose from that prompt:

- One crop (`sawit`) with five `Block`s: A–E, 10 ha each.
- A **Program**: "Replant 50 ha over 4 years", with per-period targets.
- A dashboard with: verdict lead → block board (cleared / replanted / untouched
  per block) → program progress vs. plan → cashflow bridge (production income vs.
  replanting spend) → clearing-cost strip → attention → ledger tail.
- Data gaps: "How much of each block is already cleared?" "Which blocks are still
  producing?" — asked, not assumed.

Ongoing: a WhatsApp message "Blok B land clearing selesai 3 hektar, upah 4.5jt"
flows through the existing inbox → review → confirm path as a `clearLand`
activity, and the block board and program progress move. Later, when the farm is
back to steady harvesting, the owner re-prompts the dashboard toward a harvest
rotation view — same ledger, new lens.

### 1b. Durian — establishment years

> "The durian has been growing two years; first harvest expected in 2–3 more.
> Until then it's fertilizer, labor, treatment, replacement of dead trees. I want
> cost control and pest/disease watch. If the farmer sees worms, we buy a
> treatment — that's a cost *and* an observation. And I want to see patterns:
> months with more disease, months we prune less, months it rains so much we
> barely irrigate."

What Sekebun must propose:

- Dashboard: verdict lead → milestone (countdown to expected first fruit, with
  the investment-to-date figure) → cost breakdown by category → pest watch (open
  observations with their linked treatments and costs) → observation seasonality
  (month × category heat strip) → tree census → attention → ledger tail.
- The pest/worm flow: an observation is confirmed (`observation`, category
  `pest`); buying the treatment is a cost (`buyInput`, category `treatment`)
  that can be **linked to the observation**; the rules engine schedules a
  follow-up check. One event, three views: cost, watchlist, seasonality.

## 2. Domain model changes (all additive; SwiftData `SekebunSchemaV2`)

Existing stores must keep opening. Every field below is optional or defaulted;
legacy rows remain readable. Follow the additive pattern already used by
`paymentState` and `proposalHistoryData` in [DomainModels.swift](Sekebun/Models/DomainModels.swift).

### 2.1 `Block` — first-class zones

STRATEGY.md risk #6 ("free-text blocks insufficient for palm-age zones") is
retired by this entity.

```swift
@Model final class Block {
    @Attribute(.unique) var id: UUID
    var cropID: UUID              // owning crop; farm reachable through it
    var label: String             // "A", "B", "Blok Timur"
    var areaHa: Double
    var plantedAt: Date?          // nil until (re)planted
    var displayOrder: Int
    var isSynthetic: Bool
    var seedVersion: String?
    var createdAt: Date
    var crop: Crop?               // @Relationship, deleteRule: .nullify from Crop side
}
```

- `Crop.blockLabel: String` stays for legacy display but new UI reads `blocks`.
- `Activity` gains `blockID: UUID?` (and `ExtractionDraft` gains
  `proposedBlockID: UUID?`). Routing invariant, enforced in `Activity.confirm`:
  a block must belong to the proposed crop, mirroring the existing
  crop-belongs-to-farm guard (`destinationMismatch`).
- Extraction learns block vocabulary: the prompt context for the extractor lists
  block labels per crop so "Blok B" resolves to a `proposedBlockID`. Unmatched
  block text stays in notes — unassigned over wrong.

### 2.2 Land state is derived, never stored as status flags

The block board's "30% cleared, 10% of that replanted, 70% untouched" is a
**fold over confirmed activities**, not a mutable field:

- New `ActivityType` cases (additive): `clearLand`, `plant`. Both carry
  `quantity` in hectares and optional `blockID`.
- A pure reducer in `Services/Analytics/LandState.swift`:
  `LandState.of(block:activities:asOf:)` → `{ clearedHa, replantedHa, untouchedHa }`,
  clamped to `areaHa`, monotonic per event date. Over-reporting (cleared >
  area) clamps and raises an attention item rather than crashing or hiding.
- **Baselines**: at scaffold time the owner may state "Block A is already 30%
  cleared". That answer is written as a normal confirmed `Activity`
  (`clearLand`, quantity 3.0 ha, notes "Baseline — owner stated at setup") whose
  `SourceEvidence` is the scaffold prompt itself (`kind: .text, channel: .app`).
  Provenance holds with zero new machinery: tap the number → records → the
  owner's own words.

### 2.3 Cost categories and observation categories

Two small optional enums, carried on `Activity`/`ExtractionDraft` as raw strings
(decodable-forward, same trick as `CropType` legacy cases):

- `costCategory`: `fertilizer, labor, treatment, fuel, equipment, transport, misc`
  — populated by extraction (inferred, ownable in Review) on `buyInput` /
  `transferMoney` / cost-bearing activities. Powers the cost-breakdown module.
- `observationCategory`: `pest, disease, rain, growth, irrigation, general` —
  on `observation` activities. Powers pest watch and seasonality.
- `linkedActivityID: UUID?` on `Activity` — the treatment purchase points at the
  observation that caused it. Extraction proposes the link when the evidence
  mentions it; Review shows it as one line ("Follow-up to: worms on young trees,
  12 Aug"); the rules engine uses it for follow-up checks.

### 2.4 `Program` — a multi-period intent

```swift
@Model final class Program {
    @Attribute(.unique) var id: UUID
    var cropID: UUID
    var name: String                    // "Replant 50 ha over 4 years"
    var kind: String                    // "replant" | "establishment" | custom
    var startDate: Date
    var endDate: Date
    var targetsData: Data               // [ProgramTarget] JSON, append-only versions
    var createdAt: Date
    var isSynthetic: Bool
}
struct ProgramTarget: Codable {         // one per period
    var periodStart: Date
    var periodEnd: Date
    var metric: String                  // "replantedHa" | "clearedHa" | ...
    var target: Double
    var blockIDs: [UUID]?               // optional focus blocks
}
```

Progress is always `derived actuals vs. stored targets` — actuals come from the
same land-state reducer, so a program never disagrees with the block board.
Editing targets appends a new version (the `proposalHistoryData` pattern);
history shows what the plan was when a decision was made.

### 2.5 `DashboardSpec` — the confirmed composition

```swift
@Model final class DashboardSpec {
    @Attribute(.unique) var id: UUID
    var cropID: UUID                    // one active spec per crop (v1)
    var goal: String                    // owner's words: "track clearing and cost per block"
    var modulesData: Data               // [ModuleInstance] JSON
    var revisionHistoryData: Data       // append-only [DashboardRevision]
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date
}
struct ModuleInstance: Codable {
    var moduleID: String                // must exist in ModuleCatalog
    var config: [String: JSONValue]     // validated against the module's schema
}
```

Rules:

- `moduleID` **must** resolve in the catalog; unknown IDs fail validation and the
  proposal is rejected before it reaches the owner. The AI cannot invent a module.
- Config values are validated per-module (enums, ranges, known query names). A
  config referencing a nonexistent block or category is a validation failure.
- Every accepted change (prompt or manual) appends a `DashboardRevision`
  `{date, source: prompt|manual, summary, modulesSnapshot}` — dashboards get the
  same append-only memory as proposals.

## 3. The module catalog (the "visualization modalities")

One Swift registry, `Services/Dashboard/ModuleCatalog.swift`. Each entry declares:

```
id · name · sizeClass · configSchema · dataRequirements · emptyState copy ·
whenUseful (crop/stage hints for the compiler) · renderer (SwiftUI view)
```

**Size classes are the layout grammar** (see §5): `lead`, `instrument`, `board`,
`strip`, `rows`, `band`.

The v1 catalog — thirteen modules. Six already exist in
[CropDetailView.swift](Sekebun/Views/Kebun/CropDetailView.swift) and are
*extracted*, not rewritten; seven are new (marked ●).

| # | id | Size | What it shows | Source |
|---|---|---|---|---|
| 1 | `verdict` | lead | The one sentence + hero figure the screen is about | exists (`CropVerdictBlock`) |
| 2 | `attention` | rows | Next decisions from the rules engine, with reasons | exists (`AttentionPresentation`) |
| 3 | `moneyInstrument` | instrument | Monthly net/revenue/cost chart, scrubbable | exists (`CropMoneyInstrument`) |
| 4 | `seasonBand` | band | Where the crop sits in its year | exists (`SeasonBandView`) |
| 5 | `harvestRounds` | rows | Recent harvest cycles | exists (`HarvestRoundsModule`) |
| 6 | `ledgerTail` | rows | Recent confirmed records | exists (`ActivityTimeline`) |
| 7 ● | `blockBoard` | board | One cell per block: cleared / replanted / untouched fill, % label, cost-to-date | new |
| 8 ● | `programProgress` | instrument | Actual vs. target over the program horizon; pace verdict ("3 mo ahead") | new |
| 9 ● | `cashflowBridge` | instrument | Producing-blocks income vs. program spend per period — "the old trees fund the clearing" | new |
| 10 ● | `costBreakdown` | instrument | Stacked monthly costs by `costCategory`, tap-through to records | new (generalizes `DurianCostsModule`) |
| 11 ● | `pestWatch` | rows | Open observations (pest/disease) with linked treatment + cost + days-since; resolved fold away | new |
| 12 ● | `observationSeasonality` | board | 12 months × categories heat strip; intensity = confirmed observation count | new |
| 13 ● | `milestone` | strip | Countdown to a date that matters (first fruit) + investment-to-date + trees standing | new (generalizes `DurianInvestmentModule`) |

Module contract, non-negotiable for every entry:

- **Provenance**: any number tap-through reaches its confirmed records and then
  the original evidence. No module may compute from drafts.
- **Freshness**: each module shows the compact age of its newest supporting
  record (`4h`, `19d`) in `provenance` type; the rules engine's staleness limits
  apply per crop.
- **Empty state says what to do**, not that a list is empty: the block board with
  no baseline reads "No land records yet for Block C — say how much is cleared,"
  and tapping it opens capture prefilled for that block.
- **Design tokens only** — colors, type roles, spacing, radii from DESIGN.md.
  Charts stay within the chart palette rules (revenue `accent`, costs ink 32%,
  durian's single hue at four opacities). The block board encodes state as
  fill *plus* pattern/label, never color alone.

### The `blockBoard`, precisely (the owner's "square thingy")

A grid of cells, one per block, `repeat`-style two or three across depending on
count and Dynamic Type. Each cell: the block letter at `rowTitleStrong`, area at
`data`, and a horizontally filled bar-square in three segments — replanted (solid
`accent`), cleared-awaiting (accent wash), untouched (`surfaceSunken` with a
hairline). Under it, one `data` line: `3.0 / 10 ha cleared · Rp12.4M`. A block
mid-activity this fortnight carries the breathing "now" treatment already defined
for the season strip. Tapping a cell pushes a block detail: land state over time,
that block's ledger, its costs. Squares because the owner thinks in squares; the
*fill* is the fact.

## 4. The prompt pipeline

Two compilers, one shape. Both live behind the same guardrails as extraction
([ExtractionService.swift](Sekebun/Services/ExtractionService.swift)): live AI
only via the controlled backend, deterministic fallback when offline, and the
model's output is **always a proposal object, never applied state**.

### 4.1 Farm scaffolding — "Add farm" becomes a conversation

Flow: Farm menu → **Add farm** → one free-text field ("Describe the farm — crop,
size, blocks, what's happening now") with template chips underneath (*Palm —
replanting* · *Palm — producing* · *Durian — growing*) that prefill example
prompts. Voice-to-text is the keyboard's, not ours.

The compiler receives: the prompt + the catalog + supported crops + today's
date. It returns:

```json
FarmScaffoldProposal {
  farm:   { name, location? },
  crops:  [ { type, name, areaHa?, treeCount?, stage } ],
  blocks: [ { cropRef, label, areaHa } ],
  program?: { name, kind, horizon, targets[] },
  baselines: [ { blockRef, metric, value, quotedSpan } ],   // only if stated in the prompt
  dashboard: DashboardProposal,                              // §4.2
  dataGaps:  [ { question, capturePrefill } ],
  fieldOrigins: { observed: [...], inferred: [...] }         // same legend as Review
}
```

Review screen = the existing comparison pattern, not a form: the owner's prompt
verbatim in the quoted card on top; below it, the proposed structure as a printed
receipt — farm line, crop line, a mini block board preview, the program in one
sentence, and the dashboard as a stacked list of module names. Field-origin marks
(observed/inferred) beside each, one legend. **Confirm** creates everything in
one transaction; **Adjust** unfolds an editor (add/remove/rename blocks, edit
areas, drop the program). Baselines only become records when stated or answered
— an unanswered gap creates nothing.

`dataGaps` surface after confirmation as a short stack of question cards on the
new crop's dashboard ("Which blocks are still producing?"), each routing through
normal capture → review → confirm. The dashboard is honest from minute one:
modules with data render; modules waiting on gaps show their instructive empty
state.

### 4.2 Dashboard compilation and re-prompting

The same compiler, scoped to one crop, powers three entry points:

1. **At scaffold time** — the initial composition, from the same prompt.
2. **"Tune" on the crop screen** — a quiet toolbar action on crop detail opening
   a sheet: the current goal shown as the owner's own words, a text field for
   the new ask ("add rainfall to observations", "I mostly care about costs
   now"), and a **manual mode** (reorder / remove / add-from-catalog, plain
   list drag, no prompt required).
3. **Stage transitions** — when confirmed records imply a shift (first `sell`
   on a durian; program reaching 100%), the rules engine emits an *info*
   attention item: "First durian income recorded — want the dashboard to start
   tracking harvest?" Tapping it prefills the tune sheet. **Never auto-swap.**

Compiler output:

```json
DashboardProposal {
  goal: "owner's words, normalized",
  modules: [ { moduleID, config } ],        // catalog-validated
  changes?: [ "Added: Observation seasonality", "Removed: Harvest rounds" ],
  rationale: [ { moduleID, why } ],         // one plain sentence each
  dataGaps: [ ... ]
}
```

Re-prompt review is a **diff, not a rebuild**: kept modules listed quietly,
additions and removals as the change list, with each addition's one-sentence
`why`. Confirm applies and appends a `DashboardRevision`; nothing is lost —
"Undo" is re-applying the previous revision from history.

Validation gate (deterministic, before the owner ever sees a proposal): every
`moduleID` in catalog · every config against schema · block/category references
resolve · size-class budget respected (§5) · at most one `verdict`. A proposal
failing validation is retried once with the validator errors, then falls back.

Deterministic fallback (no key / offline / failure): keyword + crop + stage
template table — e.g. `sawit` + words like *tanam ulang/replant/clearing* →
replant template (modules 1,7,8,9,10,2,6); `durian` + `growing` →
establishment template (1,13,10,11,12,2,6). The template table **is** the
fallback and the compiler's prior; live AI mainly earns its keep on block
parsing, baselines, program targets, and gap detection.

### 4.3 What prompting must never do

- Never create/modify records, programs, or blocks without the review screen.
- Never bind a module to an unconfirmed number.
- Never produce a layout outside the grammar (§5) — the validator, not the
  prompt, has the last word.
- Never let a dashboard change discard history.
- Never block on AI: manual mode and templates keep every capability reachable.

## 5. Layout grammar — how a compiled dashboard stays *designed*

The compiler orders modules; this grammar makes any valid selection land as an
intentional composition rather than a card pile. It is enforced by the
validator and by `DashboardView` itself (the renderer sorts by slot, so even a
degenerate spec renders correctly).

**Slot order is fixed:**

```
lead (0–1) → attention rows (0–1) → band (0–1) → instruments (≤2) →
boards (≤2) → strips (≤1) → rows (≤2) → ledgerTail (always last)
```

**Rhythm** (tokens from DESIGN.md; no new values):

- Section gap 17pt between modules; **within** a module, 11pt padding and 7pt
  sibling gaps. Tight inside, generous between — grouping does the hierarchy work.
- One hero number per screen (`metricHero` 28pt), and it belongs to `verdict`.
  Every other module tops out at `metric` 20pt. Two 28pt numbers is zero.
- Boards break the card cadence deliberately: `blockBoard` cells sit on
  `surfaceSunken` inside one card — never cards-in-cards, tiles-on-a-surface.
- Dense modules (`rows`, `pestWatch`) use solid `surface`, hairline-ruled, no
  glass; glass stays on the leading surfaces per DESIGN.md rule 3.
- Squint test acceptance: at a blur, a compiled dashboard must read as *one
  sentence, one chart, one board, then texture*. If two modules compete, the
  validator's size-class budget was set wrong — fix the budget, not the instance.
- Accessibility sizes reflow boards to a single column; strips to stacked rows;
  44pt minimum for anything tappable (block cells are tappable).

Entrance, scroll depth, press, and numeric transitions come from the existing
`SekebunMotion` system with the standard stagger — compiled dashboards must feel
identical in hand to the built-in screens. A newly added module rises in with
the standard entrance once, no special fanfare.

## 6. Decision layer — dashboards that argue toward action

Every dashboard `goal` registers goal-aware rules in
[RulesEngine.swift](Sekebun/Services/RulesEngine.swift) (all pure functions over
confirmed data, unit-tested like the existing set):

| Rule | Trigger | Severity |
|---|---|---|
| Program pace | actual vs. target beyond tolerance at period end | warning |
| Rotation gap | producing block unharvested > 1.5 × cadence | warning |
| Treatment follow-up | linked treatment with no follow-up observation in 14d | info→warning |
| Cost anomaly | category month spend > trailing-6-mo mean × 2 (min. sample 3) | info |
| Observation spike | category count > seasonal norm for that month | info |
| Baseline missing | module rendering on empty data for > 7d | info |

Each item keeps the existing contract: plain-language reason, link to its
records, and an action that routes through capture/review. The `verdict` module
composes its lead sentence from the highest-severity active item — the dashboard
opens on the thing that needs the owner, which is the instrument-panel promise.

## 7. Build order (checkpoints for the implementing session)

Each checkpoint ships alone, keeps `TrustInvariantTests` green, and extends them.

1. **CP-A · Blocks and land state.** `Block` model + migration, `blockID` on
   activity/draft with routing guards, `clearLand`/`plant` types, `LandState`
   reducer, block vocabulary in extraction context. Tests: routing mismatch
   throws; land state clamps; legacy stores open.
2. **CP-B · Module registry.** Extract the six existing modules from
   `CropDetailView` into catalog entries rendered generically; crop detail
   becomes `DashboardView` rendering a hardcoded per-crop default spec.
   Zero visual diff is the acceptance bar (screenshot comparison).
3. **CP-C · New modules.** `blockBoard`, `costBreakdown` (+`costCategory`),
   `pestWatch`/`observationSeasonality` (+`observationCategory`,
   `linkedActivityID`), `milestone`, `programProgress`+`cashflowBridge`
   (+`Program`). Each lands with fixtures in `FixturesCP1`-style synthetic data
   and its empty state.
4. **CP-D · DashboardSpec + manual tune.** Persisted spec per crop, revision
   history, manual add/remove/reorder sheet, validator, slot renderer.
5. **CP-E · Promptable farm creation.** Scaffold compiler (template fallback
   first, live AI behind the backend), scaffold review screen, gap cards,
   baseline-as-activity path.
6. **CP-F · Promptable tune + goal rules.** Diff proposals, stage-transition
   nudges, the goal-aware rule set.

Deferred beyond this plan: cross-farm portfolio dashboards, module marketplace,
per-block map geometry (GPS), rainfall from external data (rain stays an
observation category until real evidence demands more).

## 8. Open decisions for the owner (answer during implementation, not now)

1. Does the palm replant scenario need per-block *planting year* shown on the
   block board cell (for age-mixed estates), or is program membership enough for v1?
2. Cost categories: fixed seven above, or owner-extendable? (Recommend fixed for
   beta; extension is a migration, not a redesign.)
3. Should `Tune` live on crop detail only, or also as a long-press on the Farm
   tab card? (Recommend crop detail only until real usage says otherwise.)
