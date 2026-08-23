# CLAUDE.md

Claude Code reads this file. **The instructions live in [AGENTS.md](AGENTS.md) — read it
first and follow it in full.** It is the single source of agent truth for this repository
and is shared with Codex and any other assistant; this file only exists so Claude Code
finds it.

Do not duplicate rules here. If a rule changes, change `AGENTS.md`.

## Fast orientation

| Question | Read |
| --- | --- |
| What am I allowed to break? | `AGENTS.md` — the 15 non-negotiable rules |
| Why does the product look like this? | `STRATEGY.md`, then `docs/product/vision.md` |
| Where is everything? | `docs/README.md` (documentation map) |
| How do two people work here? | `CONTRIBUTING.md` |
| What is being worked on right now? | `.orchestration/state.json`, `todos/` |
| What did we already learn the hard way? | `docs/solutions/` |
| Why was this decided? | `docs/decisions/` |

## Before you touch Swift

The Xcode project is **generated**. `project.yml` is the source of truth and
`Sekebun.xcodeproj` is gitignored. Adding or removing a source file means:

```bash
xcodegen generate
```

Never hand-edit `project.pbxproj`; it will be overwritten and it is not tracked.

## Verification loop

```bash
Scripts/audit-cp0.sh
xcodegen generate
xcodebuild -project Sekebun.xcodeproj -scheme Sekebun \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Sekebun.xcodeproj -scheme Sekebun \
  -destination "platform=iOS Simulator,name=$(Scripts/pick-simulator.sh)" test
```

A green build is not evidence that routing, persistence, or user flows work. Changed
behaviour needs a model or UI test. See `AGENTS.md` → Verification.

## Two things agents get wrong here

1. **Defaulting.** Rule 6 forbids silently selecting the first farm, crop, block, person,
   or counterparty. Unassigned is safer than wrong.
2. **Evidence.** Rule 4 makes `SourceEvidence` immutable. An extraction or correction
   never overwrites the original. AI proposes; the owner confirms.
