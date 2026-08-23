# Slice 3 review and handoff

- Date: 2026-08-12
- Writer: Luna/Codex implementation
- Branch: `main` (this review was written on `codex/public-release`, since renamed)
- Commit policy at the time: intentionally uncommitted; no staging, commit, push, or
  branch changes performed. Superseded on 2026-08-23, when this work was committed.

## Scope completed

- Replaced the generic Review form with `What the source says`, `What Sekebun proposes`, `Where it will go`, and `What will be saved`.
- Kept the original `SourceEvidence` wording immutable and one tap away through the full-source sheet.
- Derived Inbox and Review titles from the actual crop and record kind; the Durian fixture no longer presents as Oil palm.
- Added the sale equation and payment state together, including owner-editable Unpaid, Partially paid, Paid, and an honest missing state.
- Added optional/defaulted sale payment persistence without deleting legacy enum cases or beginning filed-only/background ingestion.
- Preserved active-farm filtering, crop/farm confirmation guards, calm motion policy, and existing Sekebun brand work.

## Verification

- `Scripts/audit-cp0.sh`: passed.
- `xcodegen generate`: passed.
- Generic iOS Simulator build with `CODE_SIGNING_ALLOWED=NO`: succeeded.
- Focused model checks: 3 passed, 0 failed.
- `TrustInvariantTests`: 38 passed, 0 failed.
- `CP4DemoFlowUITests`: 5 passed, 0 failed.
- `git diff --check`: passed.

After the final explicit `nil` default was added to the persisted payment field, the generic app build passed again. Two attempts to rerun tests afterward stalled in Xcode's simulator-worker materialization phase before assertions ran (one on the iPhone 15 Pro, one through XcodeBuildMCP on iPhone 17 Pro); neither reported a test assertion failure. The 38-model/5-UI results above are the completed suite evidence from immediately before that source-only declaration hardening.

The documented iPhone 16 Pro destination was unavailable. Tests ran on the available iPhone 15 Pro simulator, UDID `DCFF5C69-C696-407F-85FA-958036EC957B`.

## Manual simulator evidence

- Inbox semantic snapshot showed `Oil palm sale`, the complete `1,850 kg × Rp2,350/kg = Rp4,347,500 · Unpaid` metric, and `Durian observation` in the expected accessibility order.
- Review semantic snapshot and screenshots showed source, proposal, destination, and outcome sections; the source sheet showed the original Indonesian text, sender, date, and immutable-source label.
- Large Dynamic Type screenshots showed wrapped equations and destination/outcome content without clipping.
- The Reduce Motion launch path passed the accessibility UI test and required no nonessential transition for the tested flow.
- Semantic accessibility labels/order and identifiers were inspected. Actual VoiceOver spoken focus was not toggled in this environment, so a real-device VoiceOver pass remains a beta follow-up.

Representative captures:

- [Full source evidence](/var/folders/cn/6bdyt3_d4j38czs4b5ksscz40000gn/T/screenshot_optimized_ab9712dc-7d4e-4b4d-95df-772536651330.jpg)
- [Review hierarchy](/var/folders/cn/6bdyt3_d4j38czs4b5ksscz40000gn/T/screenshot_optimized_d52bbea3-5d6a-4919-b388-b9669862f17a.jpg)
- [Large Dynamic Type Inbox](/var/folders/cn/6bdyt3_d4j38czs4b5ksscz40000gn/T/screenshot_optimized_903da860-43df-48b1-87b3-afa45e556be9.jpg)

## Remaining limitations

- `File only` is honestly visible but disabled; filed-only and background ingestion remain Slice 4 work.
- The additive payment field was tested with fresh in-memory stores and nil/default behavior. An archived on-disk V1 store upgrade fixture still needs to run before inviting external beta users.
- The final source-only payment-field default compiled successfully, but the post-default test reruns were interrupted by the Xcode simulator-worker stall described above; rerun the full suites after the simulator harness is healthy.
- Existing simulator build warnings about app-group entitlements, Charts `UnitPoint`, and simulator frameworks remain non-blocking and are unrelated to this Slice 3 change.

Self-review of the changed Slice 3 paths found no unresolved P0/P1 blocker. The worktree remains dirty by design so the parent task can review and decide the eventual commit boundary.
