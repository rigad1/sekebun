---
title: iOS 26 glass chrome experiment
status: proposed
created: 2026-08-25
experiment: true
---

# iOS 26 glass chrome experiment

A reversible taste branch. Do not merge until the owner has seen Chat empty, Today,
and oil palm detail against the locked mocks. Closing the PR restores `main`.

## Lock

- Glass only on chrome: tab bar, Chat composer, Record. Content stays opaque near-navy.
- Four tabs remain Today, Farm, Inbox, Chat. Inbox stays the trust product.
- Tab bar is a floating glass pill that can shrink on scroll. Record is a detached
  glass circle to the right. Press opens Log harvest / Log expense / Photo.
- Farm switcher only on Today and Farm (and Inbox/Chat only when no farm is selected).
- Chat empty is one farm sentence plus a floating glass composer. History once, leading.
  No New/compose control on an empty thread.
- Words: never "Collect". Use "Mark paid", "Log harvest", "unpaid sale".
- Cashflow: emerald = money in, amber = money out, blue only for the selected month.
- Oil palm detail: one status, one number, one action (Mark paid). Rest scrolls.
- No extra tabs. No DESIGN.md rewrite — this branch is allowed to diverge.

## Touch list

- `AppShellView` + new `ShellTabChrome`
- `ChatView` empty state and composer
- `TodayView` attention list and cashflow series
- `VerdictModule` / `CropStageHeader` for palm density
- `AttentionPresentation` copy
- UI tests that pin chrome identifiers and the Collect ban
