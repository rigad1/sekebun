---
title: August 2026 TestFlight readiness
status: not-ready
target: 2026-08-31
updated: 2026-08-09
---

# August 2026 TestFlight readiness

## Current verdict

Not ready for external testers. The prototype builds and has useful trust foundations, but routing integrity, external AI security, real onboarding, and evidence lifecycle need completion.

## Gates

### Product

- [ ] Oil palm and durian are the only active crops.
- [ ] Real owner onboarding is separate from synthetic demo mode.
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
- [ ] App icon, version/build number, support/privacy URLs, export compliance, and beta notes are complete.
- [ ] Install, upgrade, offline, restart, and crash recovery are tested on device.

## Evidence log

Record exact command, date, commit, environment, result, and artifact path for each completed gate. A checkbox without evidence is not a release proof.
