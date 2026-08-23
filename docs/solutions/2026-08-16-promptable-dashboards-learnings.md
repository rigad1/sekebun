# Reusable learnings — promptable farms and composable dashboards

Implemented from `docs/plans/2026-08-16-001-promptable-farm-dashboards-plan.md` (CP-A → CP-F).

## 1. Make the compiler unable to invent, rather than checking that it didn't

`ModuleID` is a closed enum and the renderer switches over it exhaustively, so a
module cannot exist in the catalog without drawing code — the compiler enforces the
pairing. Storing a renderer closure inside each catalog entry would have made that a
runtime concern. `ModuleInstance.moduleID` is still a **`String`** on the wire so a
spec written by a newer build stays *decodable* and fails validation loudly, instead
of failing to decode and taking the whole dashboard with it.

## 2. Derived state beats a status flag, and the fold is where the honesty lives

`LandState` is a fold over confirmed `clearLand`/`plant` records; there is no
"block is cleared" field to get out of sync. Two consequences worth reusing:

- **Clamp and report, never clamp and hide.** Over-reported clearing is capped at the
  block area *and* sets `isOverReported`, which the board surfaces. Silently capping
  would have made a data-entry error invisible.
- **Planting implies clearing.** Without that, a replanted hectare would also count as
  untouched and the three segments would not partition the block.

## 3. A grammar makes a compiled layout safe

`DashboardSlot` (ordering) is separate from `ModuleSizeClass` (styling) because
`attention` and `ledgerTail` are both dense rows but one opens a screen and the other
closes it. The renderer sorts by slot before drawing, so a hand-edited, reordered, or
foreign spec still lands as a designed composition. That is what makes it safe to let
a prompt choose modules: **the validator, not the prompt, has the last word.**

The plan's own replant template listed three instruments, which its §5 budget of two
forbids. The grammar won and the cost breakdown was dropped — when a plan contradicts
its own constraint, fix the instance, not the constraint.

## 4. Ask once, and let the module empty state name the specifics

The first cut emitted one `DataGap` per block — five near-identical cards, which is
exactly the form the cards replace. Now the gap stack asks the crop-level question
("How much of each block is already cleared?") and the block board's own empty states
name the individual blocks still waiting. Two registers for two altitudes.

Gaps also close **because a record answered them**, not because someone dismissed
them. No extra state, and answering travels the normal capture → review → confirm path.

## 5. Baselines are ordinary records with the prompt as evidence

"Block A is already 30% cleared" becomes a confirmed `clearLand` activity whose
`SourceEvidence` is the setup prompt itself. Provenance holds with zero new
machinery: tap the number → records → the owner's own words. Any "seed this as
special state" design would have needed a second provenance story.

## 6. Only warnings take the lead

`CropLedgerPresentation.leadVerdict` puts the highest-severity *warning or worse* at
the top of the screen and demotes the month's money verdict to the evidence beneath
it. Info items earn a row in the attention list, never the top. Scrubbing to a past
month falls back to the money verdict, because outstanding decisions belong to now.

## 7. "Not proposable" is a rule about compilers, not about stores

Superseded modules (`durianJourney`, `durianCosts`, `durianInvestment`) stay in the
catalog so a spec persisted against them still renders, but `isProposable == false`
keeps them off every menu and out of every compiled proposal. The *store* allows them
— by the time a composition reaches it an owner has confirmed it, and blocking them
there would punish an owner for a module they already had.

## Verification

- 174 unit tests + 8 UI tests, all passing on iPhone 17 Pro
  (`2F5EF7A9-DF67-46A4-AE04-3FCBF6FB56F5`). The documented iPhone 16 Pro destination
  was unavailable.
- Generic iOS Simulator build succeeded; `git diff --check` clean.
- Manual simulator review of: the unchanged palm and durian screens after the CP-B
  extraction, the new durian modules, the tune sheet (manual and prompt modes), the
  full add-farm → review → create → dashboard flow, and the lead verdict.
- `Scripts/audit-cp0.sh` could not run: `rg` is not installed on this machine. Not a
  regression from this work, but it means the naming and entitlement checks were not
  exercised.
