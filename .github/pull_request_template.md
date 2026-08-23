## What and why

<!-- One paragraph. Link the plan in docs/plans/ or the issue this closes. -->

Closes #

## Rules touched

<!-- AGENTS.md has 15 non-negotiable rules. Tick anything this PR comes near. -->

- [ ] Rule 4 — `SourceEvidence` stays immutable
- [ ] Rule 5 — AI proposes, owner confirms; value provenance stays distinguishable
- [ ] Rule 6 — no silent defaulting to the first farm/crop/block/person/counterparty
- [ ] Rule 7 — a crop belongs to its farm, enforced in model code and tests
- [ ] Rule 9 — dashboard numbers aggregate confirmed records only
- [ ] Rule 11 — no legacy enum removed without a migration
- [ ] Rule 13 — synthetic data only, no secrets
- [ ] None of the above

## Verification

<!-- Paste real output. "Should work" is not verification. -->

- Simulator used:
- `Scripts/audit-cp0.sh`:
- Build:
- Tests: <!-- N passed, N failed -->
- Screenshots / UI evidence:

## Known limitations

<!-- Be honest here. This repository's context is valuable because it records what was
     NOT verified. Anything you skipped, stubbed, or could not test goes here. -->

## Compound

- [ ] Added a `docs/solutions/` entry (or: this taught us nothing new)
- [ ] Added a `docs/decisions/` entry (or: no durable decision was made)
- [ ] Updated `.orchestration/state.json`
