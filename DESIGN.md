---
name: Sekebun
description: An instrument panel for one smallholder farm — dense, precise, and calm.
colors:
  accent: "light-dark(#058C3B, #2ED166)"
  accent-deep: "light-dark(#03612A, #0A612E)"
  signal: "light-dark(#D0342C, #F26257)"
  durian: "light-dark(#B57A1E, #E0A33E)"
rounded:
  element: "9pt"
  card: "15pt"
  sheet: "22pt"
spacing:
  xs: "4pt"
  sm: "7pt"
  md: "11pt"
  lg: "14pt"
  xl: "17pt"
---

# Design System: Sekebun

## Creative north star

**The instrument panel.** Sekebun is read the way a pilot reads a display: the owner
glances, finds the one thing that needs them, and acts. Every screen opens on
information, never on chrome.

The four tabs have four jobs:

- **Today** — the whole farm at a glance: what needs a decision, how money moved.
- **Farm** — the output. What each crop is worth and where it sits in its year.
- **Inbox** — the input. Evidence arrives, gets decided, and is filed by kind.
- **Chat** — the query. Ask the ledger a question, get a grounded answer.

## The three rules that shape everything

### 1. Density is range, not small text

A scale that runs 13→20pt makes every element compete, and the screen reads as bulky no
matter how tight the padding gets. Sekebun's scale runs **11→28pt**: labels sit at 11pt
and get out of the way, numbers climb to 28pt and carry the screen. Hierarchy does the
work that whitespace was doing badly.

### 2. Never say the same thing twice

A monogram badge directly above the words it abbreviates is the same fact twice, and the
floating capsule it lived in cost a quarter of the first screen. The farm name appears
**once**, in the navigation bar, where it doubles as the farm switcher. Pushed screens
use inline titles so a back button and a title share one 44pt line.

### 3. Glass floats, dense lists sit

Liquid Glass carries the layer that floats above the canvas — navigation, the tab bar,
and the surfaces that *lead* a screen. Over a plain dark ground, glass reads as a
faintly luminous panel with a specular edge: lit rather than drawn. Long record lists
use a solid tone instead, because 11–13pt type needs full contrast to stay legible.

## Color

| Token | Light | Dark | Use |
|---|---|---|---|
| `accent` | `#058C3B` | `#2ED166` | Identity, tab selection, confirmed marks, revenue series |
| `accentDeep` | `#03612A` | `#0A612E` | Pressed states |
| `accentWash` | accent 10% | accent 14% | Glyph wells, chips, the owner's chat bubble |
| `signal` | `#D0342C` | `#F26257` | Unpaid money and overdue action **only** |
| `durian` | `#B57A1E` | `#E0A33E` | Durian identity — glyphs, season band, cost series |
| `canvas` | `systemGroupedBackground` | — | Every tab and every push |
| `surface` | `secondarySystemGroupedBackground` | — | Dense record lists |
| `surfaceSunken` | `tertiarySystemGroupedBackground` | — | Tiles nested inside a surface |
| `rule` | `separator` @ 55% | — | Every hairline, 0.5pt |

Oil palm carries the app accent; durian carries its own hue. Charts use only these:
revenue `accent`, costs ink at 32%, net line ink, durian series a single hue at four
opacities. Colour is never the only carrier of status — pending, stale, and duplicate
are ink plus a distinct SF Symbol.

The navigation bar's farm menu overrides the toolbar tint to `.primary`: it is context,
not an action to shout about.

## Typography — eleven roles, 11pt to 28pt

| Role | Style | Size | Use |
|---|---|---|---|
| `sectionLabel` | caption2 semibold, uppercase, tracked | 11 | Section headers |
| `provenance` | caption2 | 11 | Trust marks, freshness, row context |
| `chip` | caption2 semibold | 11 | Pills and badges |
| `data` | caption, mono | 12 | Quantities, equations, dates |
| `caption` | caption | 12 | Secondary copy |
| `body` | footnote | 13 | Supporting copy, chat text |
| `rowTitle` | subheadline medium | 15 | Row titles |
| `rowTitleStrong` | subheadline semibold | 15 | A row title heading its group |
| `lead` | headline | 17 | The sentence a screen opens with |
| `metricCompact` | subheadline semibold mono | 15 | Values in a three-up strip |
| `metric` | title3 semibold mono | 20 | Card and tile values |
| `metricHero` | title bold mono | 28 | The one number a screen is about |
| `screenTitle` | title2 bold | 22 | Large titles, where used |

Everything is Dynamic Type; anything rendering a digit carries `monospacedDigit`.

## Layout and shape

- **Three radii:** 9pt elements, 15pt cards, 22pt sheets. Continuous corners.
- **Spacing 4 / 7 / 11 / 14 / 17.** Screen inset 14pt, section gap 17pt, card padding
  11pt. Interactive rows keep a 44pt minimum height; non-interactive rows may be denser.
- **Depth is a hairline and a glass edge.** Never a drop shadow.

## Numbers and units

One implementation per unit, in `SekebunFormatters`:

- **Money:** `Rp126M`, `Rp4.3M`, `Rp640k`, `Rp850`, `−Rp4.3M`. A tenth appears only when
  it carries information. On metrics the currency mark is set ~70% smaller and in
  secondary ink (`SekebunMoneyText`) so the *figure* lands first — reading two
  characters of currency before reaching the number defeats the point of a metric. Full precision (`Rp4,347,500`) is reserved for record sheets
  and spoken accessibility values. The rules engine uses the same formatter — no
  component may carry its own money format.
- **Weight:** `45.0 t` at and above a tonne, `1,840 kg` below it.
- **Dates:** `18 Jul`, or `18 Jul '25` outside the reference year.
- **Freshness:** a compact age — `now`, `4h`, `19d`.
- **Sale equation** (Review only): `1,850 kg × Rp2,350/kg = Rp4,347,500 · Unpaid`.

Rolling windows beat calendar buckets for anything shown as "current": Today's net is
30 days, and the cashflow card leads with the most recent month that has money in it.
Reporting `Rp0` on the first of the month is technically true and practically useless.

## Iconography

SF Symbols only, `.medium` weight, monochrome. **Never emoji, never a mixed set.** The
Farm tab uses `leaf`, freeing `tree.fill` for durian.

Records: sale `banknote` · harvest `basket` · cost `cart` · fertilize `drop` · spray
`sprinkler.and.droplets` · trim `scissors` · transfer `arrow.left.arrow.right` ·
observation `eye` · filed `archivebox`.

Marks: confirmed `checkmark.seal.fill` (accent) · needs decision `circle.dashed` ·
urgent `exclamationmark.circle.fill` (signal) · stale `clock` · duplicate `doc.on.doc`.

## Chrome

One line, on every tab:

- **Leading:** the farm name with a chevron. This *is* the switcher; its menu holds the
  farm list, "No active farm", and Settings.
- **Centre:** the screen's inline title.
- **Trailing:** Capture. The app's one global verb.

No monogram, no floating identity capsule, no large titles on pushed screens. Synthetic
farms are marked with a small `DEMO` label in the content meta line, and fixture tags
such as `[DATA DEMO SINTETIS …]` are stripped from chrome summaries while source
evidence is always rendered verbatim.

## Screen structure

**Today** — a one-line meta row (date · DEMO), then the decision stack, pulse strip,
seasons, cashflow, ledger preview. One glass card owns every outstanding decision: the
lead item is a single-line headline with money at risk tinted inside the sentence, an
inline *Mark paid* chip that routes through the normal capture → confirm path, then
dense ruled rows, then an in-place expander. Its empty state reports that records are
current, not that a list is empty.

**Farm** — full cards, not summary rows. With only two crops a thin row leaves most of
the screen empty while the questions an owner actually asks stay a tap away, so each
card carries identity, the year's hero figure, a twelve-month sparkline of the same net
series the crop's chart plots, a three-up month strip, the crop's own season band, its
next decision from the rules engine, and a **Record** button. Recording from a card is
the one input verb the output screens keep, because it carries a crop the global capture
button cannot know about. The month strip asks each crop the question that applies to
it: palm reports revenue, harvest and costs; durian reports trees, spend and expected
first fruit. No farm name — the navigation bar already carries it.

**Inbox** — triage first; evidence awaiting a decision never shares attention. Below it
six ledger folders with month rollups, opening month-grouped lists with running totals.

**Chat** — the question is a washed capsule; the answer is a glass card with a single
provenance line beneath it. No accent rail, no bubble tail, no repeated caption.

**Review** — a comparison, not a form. The owner is holding someone else's message
against what Sekebun wants to write down, so the screen shows exactly that: the source
verbatim in a quoted card, then the proposed record as a **printed receipt** —
quantity, unit price, an emphasised total, payment state, and the destination as part
of the same object. A correct reading confirms in one tap; the editor stays folded
behind *Adjust details* and only opens itself when a consequential field is missing.
Field origin (observed, inferred, calculated) is a mark beside each field with one
legend. A stock `Form` here made the most consequential screen in the app look like
Settings.

## Motion and haptics

Three rules: **motion explains a change** — if nothing changed, nothing moves;
**haptics have a vocabulary, not a volume** — each feel means exactly one thing; and
**Reduce Motion is a different design, not a disabled one** — the information still
arrives, it simply arrives at once.

Almost all of the motion budget is spent on one arc, because that arc is what the app
is for: *uncertainty → evidence → confirmation → trust*.

### The signature moment

Confirming a proposal is the instant a message from someone else becomes a record the
owner owns. It gets the only deliberate gesture in the app: a **seal that presses on**
— scaling down from 1.45 with a slight counter-rotation, `.spring(duration: 0.34,
bounce: 0.22)` — on a glass receipt that rises from the bottom edge, clear of the
navigation glass and near the thumb that just confirmed it. It carries the destination
and the figure that entered the ledger, and it is gone in four seconds. A stamp that
lingered would undercut the confidence it exists to convey.

### The rest of the vocabulary

- **Arrival.** Screens resolve rather than snap: sections rise 12pt and fade in on a
  `.smooth(0.44)` with a 50ms stagger. One orchestrated page load reads as more
  considered than a dozen scattered micro-animations, and costs nothing at rest.
- **Scroll depth.** Content recedes to 0.975 scale and 62% opacity at the scroll edges,
  so the screen reads as a stack of surfaces rather than a list that clips.
- **Press.** `.spring(duration: 0.28, bounce: 0)` at 0.975 scale. A card that settles
  reads as a physical object; bounce stays at zero because this is weight, not
  personality.
- **Liveness.** Palm harvests on a repeating cadence, so the current cycle in the season
  strip breathes on a 2.2s ease — a "now" marker the way a cursor is, not decoration.
- **Numbers.** Every figure rides `contentTransition(.numericText())`, so scrubbing the
  cashflow chart rolls the metrics like an odometer.

`SekebunMotionPolicy` still governs the capture and confirmation flow: feedback 0.15s,
disclosure 0.21s, continuity 0.32s, success 0.18s, and no looping progress.

### Haptic vocabulary

| Feel | Means |
|---|---|
| `.success` | A record was committed to the ledger |
| `.selection` | A detent passed — a month crossed while scrubbing, a tab changed |
| `.impact(.light, 0.7)` | A surface opened or closed |
| `.error` | Something could not be read or saved |

Scattering `.selection` across every tap teaches nothing. A confirmation and a scrub
tick must never feel the same.

## Trust and accessibility

- Dashboard metrics come from confirmed records only.
- Source evidence, AI proposals, and confirmed records stay visually and semantically
  distinct; original evidence is never paraphrased.
- Unassigned and no-active-farm states stay explicit.
- Interactive targets are at least 44pt; status is never colour alone; layouts reflow to
  one column at accessibility sizes.
- **Never put an `accessibilityIdentifier` on a plain container.** It propagates to every
  descendant, so each child reports the container's name to VoiceOver. Put it on the
  control it actually names — a card that navigates carries its identifier on the
  navigating link, not on the wrapper holding that link and a secondary button — or use
  `.accessibilityElement(children: .contain)` when the container really is one. Apply a
  label *before* an identifier: a label applied afterwards replaces the element and
  takes the identifier with it.
- **Glass surfaces need an explicit `contentShape`.** The glass layer draws behind the
  content and does not take touches, so a glass card used as a navigation label is only
  tappable where its text happens to be.

## Anti-patterns

- Do not restate identity that the navigation bar already carries.
- Do not introduce a second green, or use `signal` for anything but money at risk.
- Do not use a crop hue as a status colour.
- Do not put glass behind a long list of 11–13pt type.
- Do not use emoji as icons, or mix icon sets.
- Do not place capture verbs on Today, Farm, or Crop detail.
- Do not add a radius, spacing value, colour, or font size that is not listed here.
- Do not use a large navigation title on a pushed screen.
