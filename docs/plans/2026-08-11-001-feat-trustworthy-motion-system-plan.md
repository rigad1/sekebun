---
title: Trustworthy motion system for capture, review, confirmation, and Inbox
date: 2026-08-11
artifact_contract: ce-unified-plan/v1
artifact_readiness: implementation-ready
execution: code
product_contract_source: legacy-requirements
origin: docs/brainstorms/2026-08-09-beta-foundation-requirements.md
product_contract_preservation: unchanged
---

# Trustworthy motion system for capture, review, confirmation, and Inbox

## Goal Capsule

Deliver the first motion slice for Sekebun as a companion to Slice 3 of the beta foundation plan. Replace fabricated extraction theatre with truthful processing feedback. Then use one restrained, post-commit confirmation sequence to connect Review with the saved outcome and, when visible, the exact Inbox row.

The authority order is:

1. `AGENTS.md` and the product trust rules.
2. `docs/brainstorms/2026-08-09-beta-foundation-requirements.md` and `STRATEGY.md`.
3. `docs/design/inbox-review.md` and `docs/product/user-flows.md`.
4. This motion plan.
5. The external Beautiful UI reference, used only as motion inspiration.

Stop and ask before expanding this slice into asynchronous/background evidence lifecycle, a new data schema, custom navigation, or an app-wide visual redesign. Keep one writer in this dirty worktree. Preserve unrelated routing, crop-scope, and brand changes.

Execution ends when U1-U4 pass the Verification Contract, the normal-motion and Reduce Motion recordings show the same trustworthy endpoints, and no unresolved P0/P1 finding remains. The implementation tail does not include commit, push, or pull request creation unless the user asks for it.

## Product Contract

### Summary

Sekebun will use motion as a trust cue, not as decoration. The first slice covers the existing synchronous path from Capture to truthful processing, Review, successful confirmation, and the resulting receipt or Inbox update. Motion must never invent progress, delay a ready result, classify stored data, or imply a destination that the owner did not confirm.

The external reference contributes a consistent grammar: small arrivals, state morphs, bounded disclosures, targeted row reflow, and honest active-work feedback. Sekebun adapts that grammar to native SwiftUI, farm-scoped state, accessibility settings, and its evidence-first product identity.

### Problem Frame

The current five-stage extraction overlay guarantees a theatrical delay even when extraction is already complete. It animates locally inferred field claims before the actual extraction result is available. The confirmation flow also uses transient staged IDs to keep a committed draft visually Pending, so cancelled delayed work can make the UI contradict persisted truth. Finally, most non-sale confirmations do not receive an exact textual receipt.

The useful qualities of the reference site are its consistency and restraint at state boundaries. Copying its web-specific blur, hover, looping shimmer, or broad scroll reveals would conflict with Sekebun's native iPhone experience and accessibility contract.

### Actors

- **Farm owner:** captures evidence, reviews proposed structure, confirms consequential facts, and needs to know exactly where the saved record went.
- **VoiceOver or Reduce Motion user:** must receive the same state, destination, and success meaning without spatial choreography or repeated announcements.
- **Implementer/reviewer:** must preserve immutable evidence, trusted confirmation, active-farm isolation, and the current iOS 18 deployment target.

### Requirements

#### Truthful processing

- **R1.** Save immutable `SourceEvidence` before extraction begins. Motion must not change or replace source truth.
- **R2.** Remove the five fabricated extraction stages, fake progress, field-flying chips, scan line, shimmer, and minimum theatre duration.
- **R3.** If extraction finishes before a short noticeable-wait threshold, open Review immediately without flashing a loader.
- **R4.** If extraction crosses the threshold, show one compact, indeterminate, source-kind status such as `Reading receipt…`. Never show a percentage or staged discovery unless real progress exists.
- **R5.** Extraction completion or failure must cancel the delayed status reveal. No animation may delay a completed result or own a persistence action.
- **R6.** Keep the current manual-review fallback on extraction failure. Failure gets no success flourish and the preserved source remains available.
- **R7.** Cancel works during compose. After submit starts, disable Cancel and interactive dismissal until a real proposal or fallback draft exists. Resilient background capture remains deferred.

#### Review and confirmation

- **R8.** Review keeps source, proposal, destination, and outcome hierarchy legible without entrance animation. Motion is limited to consequential disclosure or value changes.
- **R9.** Set an `isConfirming` guard synchronously before confirmation. Disable repeat submission immediately.
- **R10.** Begin haptic, visual success, dismissal, or event emission only after `Activity.confirm` and its save succeed. A failed save remains in Review with an inline, announced error.
- **R11.** Emit at most one semantic feedback event for each newly successful owner action. Persistence and feedback must remain exactly once under double tap or retry.
- **R12.** Every successful activity receives a textual receipt that names the saved outcome and exact farm/crop destination. Amount is optional context, not a precondition for feedback.

#### Inbox and destination feedback

- **R13.** Persisted draft status is the sole source of truth for Pending and Confirmed sections. Transient animation state must never override classification.
- **R14.** When confirmation starts from a visible Inbox row, that same stable draft ID may reflow to Confirmed and receive one brief highlight after commit.
- **R15.** When capture starts outside Inbox, return to the originating surface and show the universal semantic receipt. Do not auto-switch tabs or claim that an offscreen row visibly moved.
- **R16.** A toast or banner is supplemental. It must not contain the only proof of persistence, must reflow at accessibility text sizes, and must not use animation duration to decide stored state.

#### Trust, accessibility, and native behavior

- **R17.** Every delayed status, receipt, highlight, or reflow carries the initiating farm ID. Revalidate before and after a delay. Cancel and clear transient presentation when the active farm changes.
- **R18.** Never retarget an in-flight capture or confirmation to a newly active farm. Unassigned remains safer than wrong.
- **R19.** With Reduce Motion enabled, replace move, scale, blur, spin, scan, symbol effects, and looping motion with an immediate change, short dissolve, or static semantic highlight. Keep the status and destination receipt.
- **R20.** VoiceOver announces processing at most once if it becomes visible, announces that Review is ready at handoff, and announces one exact post-commit receipt. Avoid duplicate success announcements or haptics.
- **R21.** At accessibility Dynamic Type sizes, prefer fade/highlight over geometry choreography. Receipts must wrap without truncating essential destination text.
- **R22.** Use native SwiftUI controls, transitions, haptics, and accessibility APIs. Keep iOS 18 behavior complete. Do not introduce custom glass or a Liquid Glass dependency in this slice.
- **R23.** Motion uses a small semantic policy, not a generic animation framework. Target routine feedback at roughly 120-180 ms, state/disclosure changes at 180-240 ms, and continuity/reflow at 280-360 ms. Keep a composed confirmation sequence within about 450 ms, excluding how long semantic text remains readable.
- **R24.** No infinite decorative loop is permitted. A native indeterminate progress indicator may run only while real work is pending.

#### Verification and future mapping

- **R25.** UI tests assert state order and endpoints through a narrow test-only timing/delay seam. Production code must not add latency to make animation testable.
- **R26.** Manual Simulator evidence covers normal motion, Reduce Motion, VoiceOver, Large Dynamic Type, light/dark appearance, interruption, and rapid double tap.
- **R27.** Today and Chat mappings remain documented but unimplemented in this slice.
- **R28.** Motion fixtures and examples use oil palm first and durian second. Legacy rice and coffee values do not re-enter active beta UI.

### Flows

- **F1 — Fast successful extraction:** The owner submits evidence. Sekebun saves the source, starts extraction, and receives a result before the noticeable-wait threshold. It cancels the status reveal and opens Review immediately.
- **F2 — Slow successful extraction:** The source is saved. After the threshold, one truthful source-kind status appears. The real result cancels that status and opens Review without a minimum dwell.
- **F3 — Extraction failure:** The source remains saved. Sekebun creates or presents the current manual-review fallback and opens Review. No success animation or AI-success claim appears.
- **F4 — Successful confirmation:** The owner taps Confirm once. The UI locks re-entry. Trusted confirmation saves. Sekebun emits one farm-scoped semantic receipt. A visible Inbox row may reflow by stable ID; other origins remain on their surface.
- **F5 — Confirmation failure:** Save fails. Review stays visible, shows and announces the error, and emits no success haptic, receipt, toast, or row highlight.
- **F6 — Farm context changes:** A farm change cancels delayed presentation from the old farm. Stored records remain correct and no stale toast, highlight, or off-farm row appears.
- **F7 — Reduce Motion:** F1-F6 reach the same screens and stored states. Spatial motion becomes immediate state, dissolve, or static highlight.

### Acceptance Examples

- **AE1 (fast path):** Given extraction finishes before the threshold, when evidence is submitted, then Review appears without a processing flash or fabricated delay.
- **AE2 (slow path):** Given extraction is still pending at the threshold, when the status appears, then it contains one truthful source-kind label and an indeterminate system indicator until the real outcome arrives.
- **AE3 (failure):** Given extraction fails, when fallback Review appears, then the original evidence remains accessible and no success cue is shown.
- **AE4 (exactly once):** Given the owner double taps Confirm, when persistence succeeds, then one `Activity` exists and one semantic receipt event is emitted.
- **AE5 (visible Inbox):** Given confirmation begins from a visible Inbox draft, when commit succeeds, then the same draft ID derives into Confirmed from persisted status and receives no more than one highlight.
- **AE6 (other origin):** Given capture begins from Today, Farm, or Chat, when commit succeeds, then the app returns to that origin with an exact textual receipt and does not switch to Inbox.
- **AE7 (farm isolation):** Given a delayed receipt is pending for Farm A, when the owner switches to Farm B, then Farm A's transient feedback is cancelled and no Farm A content appears in Farm B.
- **AE8 (Reduce Motion):** Given Reduce Motion is enabled, when F2 and F4 run, then all meaning remains present while spatial, looping, and scale effects are absent.
- **AE9 (large text and VoiceOver):** Given an accessibility text size and VoiceOver, when confirmation succeeds, then the full farm/crop receipt wraps legibly and is announced once.
- **AE10 (crop scope):** Given any motion demo or test fixture, then visible crop content is oil palm or durian only, with oil palm first in defaults.

### Success Criteria

- Fast extraction is never held for choreography.
- Processing UI describes only real work and contains no invented progress.
- Every confirmed activity has one exact semantic receipt.
- Inbox classification always matches persisted status.
- Normal motion and Reduce Motion produce identical business endpoints.
- No delayed presentation crosses active-farm context.
- Manual recordings show calm, native continuity without input jank, text truncation, or repeated accessibility feedback.

### Scope Boundaries

In scope:

- Capture, real processing state, Review, confirmation, semantic receipt, and visible Inbox row feedback.
- A small shared motion/timing policy and a UI-test seam.
- Normal, Reduce Motion, VoiceOver, and Dynamic Type acceptance evidence.

Deferred:

- Persistent asynchronous ingestion states, leave-immediately capture, background retry, filed-only outcomes, and proposal versioning. These belong to beta foundation Slice 4.
- Today insight-card and chart motion.
- Chat message insertion, truthful thinking disclosure, and source/chunk reveal.
- Search, bulk selection, correction history, custom sidebars, tables, code views, or fine-tuning UI.
- New Liquid Glass surfaces. A later structural Slice 3 implementation may use native iOS 26 glass with an iOS 18 fallback, but this motion slice does not require it.

Out of scope:

- Web hover states, scroll-triggered section reveals, word-by-word blur streaming, decorative shimmer, fake progress, and animated field extraction theatre.
- Data-model migration, trusted confirmation redesign, or replacement of SwiftUI navigation.

### Dependencies and Sources

- Product direction: `STRATEGY.md`, `PRODUCT.md`.
- Parent sequence: `docs/plans/2026-08-09-001-beta-foundation-plan.md`, Slice 3.
- Static review hierarchy: `docs/design/inbox-review.md` and `docs/design/figma-beta-prototype.md`.
- User flows: `docs/product/user-flows.md`.
- Farm-scoped delayed-state learning: `docs/solutions/2026-08-09-cross-farm-confirmation-guard.md`.
- Active crop-scope learning: `docs/solutions/architecture-patterns/separate-active-scope-from-persisted-compatibility.md`.
- Motion reference: [Beautiful UI](https://beautiful-ui-five.vercel.app/).
- Native motion principles: [Apple Human Interface Guidelines — Motion](https://developer.apple.com/design/human-interface-guidelines/motion).
- Reduced Motion criteria: [Apple App Store Connect accessibility evaluation criteria](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria).
- SwiftUI APIs: [`accessibilityReduceMotion`](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion) and [`ContentTransition`](https://developer.apple.com/documentation/swiftui/contenttransition).

## Planning Contract

### Key Technical Decisions

- **KTD1 — Start with one trust-critical vertical slice.** Implement Capture -> truthful processing -> Review -> Confirm -> receipt/visible Inbox feedback. Defer Today and Chat code. *(session-settled: user-approved — chosen over a full-app-at-once rollout because the narrow slice preserves reliability and prevents scattered polish.)* Governs R2-R27 and U1-U4.
- **KTD2 — Persisted status owns classification.** Delete the visual dependency on staged confirmed IDs. A post-commit event may request presentation only; it never decides which Inbox section contains a draft. This prevents cancelled animation work from contradicting stored truth. Governs R13-R17 and U4.
- **KTD3 — Real work owns processing duration.** Use a cancellable noticeable-wait threshold for presentation. Never use a minimum loader dwell. This avoids a flash on fast work and avoids fabricated progress on slow work. Governs R2-R7 and U2.
- **KTD4 — One semantic motion policy.** Define a small set of roles: feedback, disclosure, continuity, success, and reduced-motion substitution. Do not build a general animation engine or test raw duration constants. Governs R19-R25 and U1.
- **KTD5 — Confirmation is commit-first and exactly once.** Lock re-entry before calling trusted confirmation. Emit haptic, receipt, dismissal, and optional reflow only after a newly successful save. Governs R9-R16 and U3-U4.
- **KTD6 — Transient presentation is farm-scoped asynchronous state.** Every delayed consumer carries and rechecks the initiating farm ID and cancels on context change. Governs R17-R18 and U1-U4.
- **KTD7 — Native semantic fallbacks preserve meaning.** Reduce Motion removes spatial choreography but keeps status, destination receipt, and static highlight. VoiceOver receives one announcement per meaningful state boundary. Governs R19-R22 and U1-U4.
- **KTD8 — No new glass dependency.** The app targets iOS 18. This slice uses existing native surfaces and system materials. Any future Liquid Glass work must use iOS 26 APIs with an iOS 18 fallback and must be justified by structure, not decoration. Governs R22 and U1-U4.

### High-Level Technical Design

Motion changes presentation only. The business path remains `SourceEvidence -> ExtractionProposal -> Activity.confirm -> persisted status`. A testable presentation policy decides whether to show a delayed processing status and how to substitute motion for accessibility. Presentation tasks are cancellable and never retain ownership of evidence, drafts, or activities.

```mermaid
sequenceDiagram
    actor Owner
    participant Capture
    participant Evidence as SourceEvidence
    participant Extract as Extraction service
    participant Review
    participant Confirm as Activity.confirm
    participant Event as Semantic receipt event
    participant Inbox

    Owner->>Capture: Submit evidence
    Capture->>Evidence: Insert and save immutable source
    Capture->>Extract: Start real extraction
    par Noticeable-wait presentation
        Capture-->>Capture: Show compact status only if still pending
    and Real result
        Extract-->>Capture: Proposal or fallback
    end
    Capture->>Review: Immediate handoff when result is ready
    Owner->>Review: Confirm once
    Review->>Confirm: Validate and persist
    Confirm-->>Review: Newly committed activity
    Review->>Event: Emit exact farm-scoped receipt
    Event-->>Inbox: Optional targeted highlight when visible
    Note over Inbox: Section derives only from persisted draft status
```

```mermaid
stateDiagram-v2
    [*] --> Compose
    Compose --> ProcessingHidden: Submit and source saved
    ProcessingHidden --> Review: Fast proposal or fallback
    ProcessingHidden --> ProcessingVisible: Threshold passes while work is pending
    ProcessingVisible --> Review: Real proposal or fallback arrives
    Review --> Committing: Confirm, set re-entry guard
    Committing --> Review: Save error and announced inline error
    Committing --> Committed: Successful new save
    Committed --> OriginReceipt: Origin is Today, Farm, or Chat
    Committed --> InboxConfirmed: Origin is visible Inbox
    OriginReceipt --> [*]
    InboxConfirmed --> [*]
    note right of ProcessingVisible
      Reduce Motion changes presentation,
      never business state or destination.
    end note
```

### Motion Grammar

| Role | Meaning | Normal presentation | Reduce Motion / accessibility presentation |
|---|---|---|---|
| Feedback | Direct response to a tap | 120-180 ms press tint/scale if already established | Tint or opacity only |
| Disclosure | Owner reveals or changes consequential detail | 180-240 ms targeted content transition | Short dissolve or immediate state |
| Continuity | Same object changes screen/section | 280-360 ms targeted transition using stable identity | Immediate placement plus static highlight |
| Success | A new commit succeeded | One haptic, symbol/text state, exact receipt | One haptic if enabled, exact receipt, static highlight |
| Active work | Real extraction remains pending | Delayed compact native indeterminate progress | Same text; static or reduced system indication |

Use a decelerating, non-bouncy curve for state changes. Avoid blanket `.animation(value:)` on `List` or `Form`; animate only the state mutation named by the flow. Keep semantic text visible long enough to read independently of the transition duration.

### Implementation Constraints

- Preserve `SourceEvidence` insertion and save before extraction.
- Do not change `Activity.confirm` ownership, farm/crop validation, or idempotency unless a failing test proves a small API refinement is necessary.
- Do not hand-edit generated Xcode project contents. Run `xcodegen generate` after adding or renaming source files.
- Do not use `DemoClock` as the motion clock. Add a narrowly named presentation timing policy or launch override.
- Any `Task.sleep` is permitted only for delayed presentation or brief post-commit presentation. It must be cancellable and must not gate persistence or readiness.
- At accessibility text sizes, do not force the receipt into a capsule with a fixed line limit.
- Do not add production latency for UI tests.
- Keep fixtures synthetic and palm/durian-only.

### Sequencing

1. U1 establishes semantic policy, test timing, and farm-scoped presentation primitives.
2. U2 removes fabricated processing and proves fast, slow, and failure paths.
3. U3 makes confirmation commit-first, exactly once, and universally legible.
4. U4 changes Inbox classification to persisted truth and adds optional targeted presentation.

U2 and U3 may be developed after U1, but U4 depends on the semantic event contract from U3. Keep one writer across all units because the relevant files already contain uncommitted work.

### Risks and Controls

- **Current static Review hierarchy is still changing.** Implement motion with the Slice 3 source/proposal/destination/outcome hierarchy. Do not polish the generic form into a permanent contract.
- **Animation can outlive farm context.** Store the originating farm ID, cancel on farm change, and recheck immediately before presentation.
- **Transient state can contradict persistence.** Derive Inbox sections only from `draft.status`; use transient state only for highlight/focus.
- **A loader test can recreate fake latency.** Use a UI-test-only delay seam; production has no minimum dwell.
- **XCUITest cannot prove animation frames.** Assert identifiers and endpoints in automation. Record normal and Reduce Motion Simulator passes for motion quality.
- **Broad implicit list animation can move unrelated records.** Scope animation to the exact draft ID and status update.
- **Button feedback can replay despite idempotent persistence.** Use synchronous re-entry protection and emit feedback only for the newly successful owner action.

## Implementation Units

### U1. Add the semantic motion and presentation policy

**Goal:** Give the first slice one small, native, accessible policy for timings, substitution, cancellation, and deterministic UI tests.

**Requirements:** R17-R25, R28. **Decisions:** KTD4, KTD6-KTD8.

**Likely files:**

- New `Sekebun/Views/Components/SekebunMotion.swift` or an equivalently narrow name.
- `Sekebun/SekebunApp.swift` or existing UI-test launch configuration.
- Focused unit tests under `SekebunTests/` if the policy contains behavior beyond constants.

**Approach:**

- Define named semantic roles and reduced-motion substitutions. Keep the API small enough to delete or change without a migration.
- Read `accessibilityReduceMotion` at the view boundary. Pass semantic intent into helpers rather than hiding global environment access in business services.
- Add a UI-test-only configuration for noticeable-wait and presentation delays. It must preserve state order and must not appear in normal launches.
- Provide cancellable presentation task ownership that views clear on disappearance and active-farm change.
- Reuse existing native press styles where appropriate. Consolidate only when it removes meaningful duplication.

**Test scenarios:**

- Normal policy returns bounded feedback, disclosure, and continuity roles.
- Reduced-motion policy selects no spatial transition or loop.
- Test launch configuration shortens presentation delays without altering stored state.
- Farm change cancels a pending presentation task.

**Verification:** Unit tests prove policy selection and cancellation behavior. A small preview or sample screen demonstrates normal and reduced variants without relying on production data.

### U2. Replace extraction theatre with truthful processing

**Goal:** Make capture wait only for real extraction while preserving evidence and providing calm feedback only when waiting is noticeable.

**Requirements:** R1-R7, R19-R21, R24-R26, R28. **Decisions:** KTD1, KTD3, KTD4, KTD6-KTD8.

**Likely files:**

- `Sekebun/Views/Capture/CaptureFlowView.swift`
- `Sekebun/Views/Capture/ExtractionTheaterView.swift` (replace, rename, or retire)
- `Sekebun/Views/Capture/CaptureIntegrationContract.swift`
- `SekebunUITests/CP4DemoFlowUITests.swift`
- A focused motion/accessibility UI-test file if separation improves clarity

**Approach:**

- Preserve source insertion and save before starting extraction.
- Run real extraction and a cancellable noticeable-wait presentation task. If extraction wins, cancel the presentation and hand off immediately.
- Replace the five-stage view with one compact status that uses source kind and a system indeterminate indicator.
- Remove local regex-driven recognized-field claims, scan line, progress count, flying chips, shimmer, and fixed sleeps.
- On extraction failure, present the current fallback proposal with the source intact and no success animation.
- Disable Cancel and interactive dismissal after submit until a real proposal or fallback draft exists. Do not expand this into background capture.
- Use a restrained opacity/continuity transition into Review. Use shared geometry only if it remains stable with Dynamic Type and Reduce Motion; otherwise prefer opacity.

**Test scenarios:**

- Fast extraction reaches Review without a processing-status identifier ever appearing.
- Injected slow extraction shows exactly one truthful status, then Review.
- Failure reaches manual Review with the original source.
- Compose can cancel; processing cannot be dismissed into an evidence-without-draft gap.
- Farm change or view disappearance cancels visual delay without cancelling or retargeting business truth.
- VoiceOver announces processing no more than once and announces Review readiness.
- Reduce Motion has no spatial, scan, scale, blur, or loop behavior.

**Verification:** Update the old deterministic-theatre UI test so it proves F1-F3 endpoints rather than waiting for animation to idle. Record fast, slow, failure, and Reduce Motion Simulator passes.

### U3. Make confirmation feedback exact, universal, and commit-first

**Goal:** Give every successful activity one exact, accessible receipt without allowing feedback to precede or replay persistence.

**Requirements:** R8-R12, R15-R23, R25-R28. **Decisions:** KTD1, KTD4-KTD8.

**Likely files:**

- `Sekebun/Views/Review/ReviewProposalView.swift`
- `Sekebun/Views/Capture/CaptureIntegrationContract.swift`
- `Sekebun/Services/DemoClock.swift` or a renamed, narrower confirmation-presentation event service
- `Sekebun/Views/Shell/AppShellView.swift`
- `SekebunTests/TrustInvariantTests.swift`
- `SekebunUITests/CP4DemoFlowUITests.swift`

**Approach:**

- Set `isConfirming` synchronously before invoking trusted confirmation and disable the action.
- On save error, clear the guard as appropriate, keep Review visible, focus the error, and emit no success presentation.
- On a newly successful action, emit one semantic event containing the activity identity, initiating farm identity, crop/destination copy, optional amount, and origin context needed for presentation.
- Keep the event transient. Do not redesign persisted models merely for animation.
- Build one receipt style that works for sales and non-sales, wraps at accessibility sizes, and remains readable independently of animation.
- Coordinate a short post-commit button/receipt/dismiss sequence without delaying the stored result. Remove duplicate haptics and announcements between Review, Inbox, and shell consumers.
- Return to the originating surface. Never auto-switch to Inbox.

**Test scenarios:**

- Rapid double tap creates one activity and one success event.
- Existing idempotent retry does not replay owner-action feedback incorrectly.
- Save error stays in Review and announces one inline error.
- Palm sale, palm activity, and durian observation each produce exact farm/crop receipt text; amount appears only where relevant.
- Farm change before delayed presentation cancels the old receipt.
- VoiceOver announces success once. Large text shows the full destination.
- Reduce Motion retains receipt and semantic highlight without move, scale, or symbol choreography.

**Verification:** Model/service tests prove exactly-once persistence and farm identity. UI tests prove one receipt and the correct origin. Manual accessibility passes prove reading order, wrapping, focus, and haptic/announcement restraint.

### U4. Make Inbox truth immediate and motion optional

**Goal:** Derive Pending and Confirmed directly from persistence, then add a targeted, farm-safe highlight when the affected Inbox row is visible.

**Requirements:** R13-R21, R23-R28. **Decisions:** KTD1, KTD2, KTD4-KTD8.

**Likely files:**

- `Sekebun/Views/Inbox/InboxView.swift`
- `Sekebun/Services/DemoClock.swift` or its narrowed replacement
- `Sekebun/Views/Shell/AppShellView.swift`
- `SekebunTests/TrustInvariantTests.swift`
- `SekebunUITests/CP4DemoFlowUITests.swift`
- Focused motion/accessibility UI tests

**Approach:**

- Remove `stagedConfirmedDraftIDs` or any equivalent override from section classification.
- Let query data and `draft.status` move the stable ID to Confirmed immediately after commit.
- Replace the prepare/post two-event dependency with one post-commit semantic presentation event.
- If the row is visible in Inbox and belongs to the active farm, animate only that row's targeted insertion/removal and apply one brief confirmed highlight.
- Avoid matched-geometry or flying-row promises inside `List`. At large text or Reduce Motion, make relocation immediate and use a static semantic highlight.
- Guard every event consumer by farm identity. Cancel pending highlight/focus/toast work and clear transient IDs on active-farm change or query disappearance.
- Keep Inbox's active-farm plus unassigned query contract. Never reveal another farm's content.

**Test scenarios:**

- A confirmed draft appears in Confirmed immediately from persisted status even if presentation is cancelled.
- The same stable ID appears exactly once and receives at most one highlight.
- An offscreen Inbox does not claim a visible relocation.
- Active-farm change during presentation clears transient state and shows no stale content or toast.
- Unassigned drafts remain visible only where the existing Inbox contract permits.
- Reduce Motion and accessibility Dynamic Type reach the same section and expose the same status text.

**Verification:** Automated tests assert section membership, stable identity, farm isolation, and cancellation. Manual recordings compare normal reflow with immediate reduced-motion placement.

## Verification Contract

Run checks in this order after the implementation diff is stable. If `iPhone 16 Pro` is unavailable, inspect destinations and record the exact substitute.

| Gate | Command or evidence | Pass condition |
|---|---|---|
| Diff hygiene | `git diff --check` | No whitespace errors; no unrelated user changes overwritten. |
| Privacy/product audit | `Scripts/audit-cp0.sh` | Audit passes with synthetic data and no secret/private-data regression. |
| Project generation | `xcodegen generate` | Generated project matches `project.yml`; no hand-edited project drift. |
| Build | `xcodebuild -project Sekebun.xcodeproj -scheme Sekebun -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` | Build succeeds. |
| Unit/integration tests | `xcodebuild -project Sekebun.xcodeproj -scheme Sekebun -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test` | Trust, confirmation, policy, and UI endpoint tests pass. |
| Normal-motion evidence | Simulator video of F1-F6 | No fabricated wait, duplicate feedback, stale farm state, truncation, or input blocking. |
| Accessibility evidence | Simulator video/screenshots with Reduce Motion, VoiceOver, accessibility text size, light/dark, and reduced transparency | Same business endpoints and semantic feedback; no prohibited spatial/looping motion. |
| Interruption evidence | Background/foreground, farm switch during pending presentation, rapid double tap | Presentation cancels safely; persistence remains exactly once and correctly scoped. |

XCUITest proves state order, identifiers, and endpoints. It is not proof of animation frame quality. Keep the normal and Reduce Motion recordings with the implementation handoff or the repository's established review artifact location.

## Definition of Done

The slice is done when:

- U1-U4 meet their listed test scenarios and verification outcomes.
- The five-stage extraction theatre and fixed minimum wait no longer execute.
- Fast, slow, and failure extraction paths preserve the source and reach the correct Review endpoint.
- Every newly successful activity produces one exact textual receipt after commit.
- Inbox Pending/Confirmed membership derives only from persisted status.
- All delayed presentation is farm-scoped, cancellable, and unable to retarget business state.
- Reduce Motion, VoiceOver, and accessibility Dynamic Type preserve status, destination, and success meaning.
- Active beta UI and fixtures remain oil-palm-first and durian-second.
- The audit, build, test, and manual evidence gates pass.
- Review has no unresolved P0/P1 findings.
- No dead-end animation framework, abandoned experiment, fake latency, unused keyframe code, or duplicate presentation path remains in the diff.
- Any reusable lesson learned during implementation is added under `docs/solutions/` after it is verified.

## Appendix

### Beautiful UI component mapping

| Reference component | Sekebun disposition | Product mapping |
|---|---|---|
| Loading State | Adapt now | Compact truthful source-kind processing with real indeterminate work. |
| Thinking | Defer | Later Chat disclosure for a real request state; no theatrical reasoning. |
| Streaming Text | Defer and simplify | Later Chat may reveal complete chunks/sources; reject word blur and fake typing. |
| Approval Card | Adapt now | Review selection, committed confirmation, and clear error/success state. |
| Tool Chips | Reject for this slice | Agent-tool chrome is not part of the beta; provenance chips may be considered later. |
| Task Rows | Adapt now | Stable-ID Inbox status change with targeted highlight. |
| Chat | Defer | Add honest request state and accessible insertion only in a later Chat slice. |
| Prompt Bar | Keep native | Current composer behavior stays native; no web prompt-bar imitation. |
| Recommendation Card | Defer | Later Today attention/insight presentation with evidence provenance. |
| Context Cards | Defer | Later provenance/source disclosures in Review and Today. |
| Diff Table | Defer | Possible future correction/proposal comparison; not first-slice code. |
| Records Table | Reject | Use native Lists and detail screens, not web tables. |
| Filter Table | Defer | Later targeted Inbox filtering/reflow; no broad list animation now. |
| Sidebar Nav | Reject | Preserve system `TabView` and native navigation. |
| Search | Defer | No motion work before the search feature exists. |
| Insight Cards | Defer | Later Today paging and confirmed-metric transitions. |
| Code Block | Reject | Outside product identity. |
| Fine-tune Card | Reject | Outside product identity. |
| Selection Actions | Reject for beta | No bulk-action choreography in the current smallholder flow. |

### Reference-site motion inventory

The audited site uses nine recurring keyframes: fade-in, fade-up, pop-in, stream-in, pixel-on, shimmer-text, spin, caret-blink, and equalizer bounce. Its useful timing bands are about 100-200 ms for direct feedback, 200-400 ms for state/layout change, and 600 ms for page-section arrival. Its repeated decelerating easing is close to `cubic-bezier(0.23, 1, 0.32, 1)`.

Sekebun borrows the consistent timing hierarchy and targeted state transitions. It does not borrow the recurring decorative loops, blanket section arrival, blur streaming, hover behavior, or web component shapes. The site includes a reduced-motion fallback that nearly eliminates animations; Sekebun goes further by retaining semantic state changes through dissolve, highlight, text, and accessibility announcements.

### Deferred Today and Chat grammar

- **Today:** use numeric content transitions only for confirmed metric changes; use a targeted record-linked highlight after a relevant commit; keep provenance and freshness visible. Do not animate the whole dashboard on load.
- **Chat:** insert complete message/chunk blocks and reveal sources when actually available. A thinking indicator must reflect a real request, respect Reduce Motion, and have a static labeled fallback. Do not stream words with blur or run an unbounded decorative ellipsis.
