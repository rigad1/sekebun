---
title: Manual simulator use pollutes the next UI test run
date: 2026-08-23
last_updated: 2026-08-23
category: verification
module: SekebunUITests, StoreMode
problem_type: false_signal
component: xcuitest
severity: medium
tags:
  - uitests
  - simulator
  - appstorage
  - false-negative
  - dogfooding
---

# Manual simulator use pollutes the next UI test run

## What happened

Driving the owner-mode flow by hand on iPhone 17 Pro — install, choose owner mode,
walk to the scaffold proposal — left the app installed on that simulator with
`sekebun.store-mode` set to `owner` and a live app instance still running.

The next full suite run on the same device reported **192 passed, 1 failed**:
`CP4DemoFlowUITests.testFarmChangeClearsPriorChatContext` timed out waiting for
`chat-provenance`. The failure looked like a regression from the copy change that
had just been made, because it arrived in the same run.

It was not. The same test passed in isolation on a cleared container, and the full
suite then passed 193/193 on the same cleared container. The changed code was a
dashboard goal string and a scaffold review layout; chat reads neither.

## Why it is worth writing down

`--ui-testing` swaps in an in-memory store and pins `StoreMode` to `.demo`, which
makes the suite look immune to prior state. It is not: the flag governs what the app
*does at launch*, not what is already sitting in the app container or whether an
instance of the app is already running on the device.

This will recur, and more often from now on, because real-owner mode exists
specifically so the app gets used by hand. Manual use and automated verification now
compete for the same simulator.

## What to do

Before trusting a UI test result on a device that has been driven manually:

```sh
xcrun simctl uninstall <udid> com.rigad.sekebun
```

Or `xcrun simctl erase <udid>` for a full reset. Either way, re-run before concluding
anything about a failure.

More generally: when a test fails in the same run as an unrelated-looking change,
establish whether the failure is deterministic before debugging the change. Running
the single test in isolation costs a minute and distinguishes a real regression from
an environmental one.

## Related weakness this surfaced

`testFarmChangeClearsPriorChatContext` waits 5 seconds for `chat-provenance` after an
async chat response, and the test takes ~100 seconds end to end. The eight UI tests
account for roughly 526 of the suite's ~900 seconds. A short timeout on an async
response inside a long, slow test is the classic shape of an intermittent failure
under load. The timeout should be raised or the wait made deterministic, independent
of the pollution issue above.

## Related

- [[2026-08-16-promptable-dashboards-learnings]]
