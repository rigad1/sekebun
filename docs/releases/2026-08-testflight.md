---
title: TestFlight readiness
status: not-ready
target: unscheduled
updated: 2026-08-23
---

# TestFlight readiness

## Current verdict

Not ready for external testers. The prototype builds and has useful trust foundations,
but routing integrity and external AI security are incomplete.

The original 2026-08-31 target was dropped on 2026-08-23. It was set before six days of
lost development time, and the controlled backend that gate "Live AI uses a controlled
backend" requires does not exist in any form. No replacement date is set: the next
milestone is the owner using the app on real evidence, and that should inform the date
rather than the other way round.

The single remaining hard blocker for *external* testers is the backend. Note that it is
not a blocker for the owner's own use — rule 12 forbids shipping a provider secret for an
external beta, and a single owner running their own build with their own Keychain key is
not an external beta.

## Gates

### Product

- [x] Oil palm and durian are the only active crops. Rice and coffee remain only as display names for legacy persisted enum cases, per rule 11, and UI tests assert their absence from active screens.
- [x] Real owner onboarding is separate from synthetic demo mode. (2026-08-23, StoreMode; 193 tests pass)
- [ ] One routine palm flow and one durian observation flow pass end to end.

### Data integrity

- [ ] Active farm is explicit.
- [ ] Cross-farm crop/block confirmation is rejected.
- [ ] Share queue states and retries are visible.
- [ ] Duplicate evidence does not create duplicate records.
- [ ] Filed-only evidence survives restart.
- [ ] SwiftData migration/recovery is tested before schema changes ship.

### UX/accessibility

- [ ] Processing is brief and calm.
- [ ] Review distinguishes source, inference, calculation, and missing data.
- [ ] Quantity, unit price, total, payment state, and destination are legible together.
- [ ] Dynamic Type, VoiceOver, Reduce Motion, dark/light, and grayscale checks pass.

### Security/privacy

- [ ] Live AI uses a controlled backend; no provider secret ships in the app.
- [ ] API data retention and logging behavior are documented.
- [ ] Real evidence is excluded from repository fixtures and screenshots.
- [ ] Privacy disclosures match actual data handling.

### Build/release

- [ ] Privacy audit passes.
- [ ] Simulator build and unit/UI suites pass.
- [ ] Device Release archive signs with the intended identifiers/team.
- [ ] Share extension/App Group works in the signed build.
- [x] Bundle identifiers are real, not placeholders. (2026-08-23, com.example -> com.rigad.sekebun)
- [ ] `DEVELOPMENT_TEAM` is set to the real Apple Developer Team ID. `Scripts/verify-built-product.sh` refuses to run while it is the placeholder.
- [ ] App icon, version/build number, support/privacy URLs, export compliance, and beta notes are complete.
- [ ] Install, upgrade, offline, restart, and crash recovery are tested on device.

## Evidence log

Record exact command, date, commit, environment, result, and artifact path for each completed gate. A checkbox without evidence is not a release proof.
