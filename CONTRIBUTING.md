# Contributing to Sekebun

Sekebun was built by one person with AI agents. It is now worked on by more than one
person, so coordination that used to live in someone's head has to live here.

Read [AGENTS.md](AGENTS.md) before your first change. Its 15 non-negotiable rules are
product law, not style preference — most of them encode a trust guarantee we make to the
farm owner, and breaking one silently is the worst thing you can do to this codebase.

## Setup

Requirements:

- macOS with Xcode 26 or newer (iOS 18+ SDK). The primary author develops against
  `Xcode-beta.app`; if a build only fails for you, compare `xcode-select -p` first.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.42+ — `brew install xcodegen`
- [ripgrep](https://github.com/BurntSushi/ripgrep) — `brew install ripgrep` (used by `Scripts/audit-cp0.sh`)
- [jq](https://jqlang.github.io/jq/) — `brew install jq` (used by `Scripts/ensure-ios27-simulator.sh`)

```bash
git clone https://github.com/rixanger/sekebun.git
cd sekebun
xcodegen generate
open Sekebun.xcodeproj
```

**`Sekebun.xcodeproj` is generated and gitignored.** `project.yml` is the source of
truth. Adding, renaming, or deleting a source file means editing `project.yml` (if the
glob does not already cover it) and re-running `xcodegen generate`. Never hand-edit
`project.pbxproj` — your change will be silently discarded and it is not in git.

For live AI features, `cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig` and
set `OPENAI_API_KEY`. That file is gitignored. Never commit a key, and never paste one
into a plan, issue, or handoff.

## Branches

| Branch | Meaning |
| --- | --- |
| `main` | Integration branch. Always builds and passes tests. |
| `feat/<slice>` / `fix/<slice>` / `docs/<slice>` | Your work. Short-lived. |
| `archive/pre-squash-history` | The CP0–CP4 development history that `1e38684` squashed. Its tree is identical to that commit. Read-only. |
| `master` | Strict ancestor of `archive/pre-squash-history`, kept only until someone confirms it can go. Do not build on it. |

Both archive branches are local-only history. Nothing depends on them; they exist so the
early development record is not lost to the squash.

Never commit directly to `main`. Open a pull request, get one review, squash-merge.

## Ownership: avoiding collisions

The old model was "one writer per worktree" — a single-author rule that does not survive
two people. Replace it with **claim before you write**:

1. Claim the work in a GitHub issue (assign yourself) *before* the first commit.
2. Announce which top-level areas you are touching. The natural seams are:

   | Area | Paths |
   | --- | --- |
   | Domain + persistence | `Sekebun/Models/`, SwiftData migrations |
   | Extraction + rules | `Sekebun/Services/Extraction*`, `RulesEngine`, `GoalAwareRules` |
   | Dashboards | `Sekebun/Services/Dashboard/`, `Sekebun/Views/Dashboard/` |
   | Scaffold / farm creation | `Sekebun/Services/Scaffold/`, `Sekebun/Views/Scaffold/` |
   | Capture / review / inbox | `Sekebun/Views/Capture/`, `Sekebun/Views/Review/`, `Sekebun/Views/Inbox/` |
   | Design system | `Sekebun/Views/Components/Sekebun*.swift` |

3. `Sekebun/Models/DomainModels.swift` (~1,200 lines) is the one file both of you will
   want at once. Coordinate explicitly before restructuring it, and prefer additive
   changes while someone else has an open branch.

`.orchestration/state.json` still tracks the *current slice* — its `writer` field now
names a GitHub handle rather than "the writer", and it is advisory. The issue assignment
is authoritative.

## The work loop

Sekebun uses a compound-engineering loop: `Strategy → Brainstorm → Plan → Work →
Simplify → Review → Compound`. In practice, for anything larger than a bug fix:

1. **Plan.** Write `docs/plans/YYYY-MM-DD-NNN-<slice>-plan.md` with checkpoints and
   acceptance criteria. Cross-cutting work without a plan gets sent back.
2. **Work.** Implement checkpoint by checkpoint. Keep unrelated changes out.
3. **Verify.** See below. Record the exact simulator you used.
4. **Review.** Open the PR. Accepted findings become files in `todos/` only if they are
   deferred; fix them in-branch if they are P0/P1 for the slice.
5. **Compound.** If the work taught the system something durable, add
   `docs/solutions/YYYY-MM-DD-<lesson>.md`. If it settled a question permanently, add
   `docs/decisions/NNNN-<decision>.md`.

Where things live is documented in [docs/README.md](docs/README.md). Respect it —
the value of that tree is that everyone looks in the same place.

## Verification

Proportional to the change, but for anything touching Swift:

```bash
Scripts/audit-cp0.sh
xcodegen generate
xcodebuild -project Sekebun.xcodeproj -scheme Sekebun \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Sekebun.xcodeproj -scheme Sekebun \
  -destination "platform=iOS Simulator,name=$(Scripts/pick-simulator.sh)" test
```

`Scripts/pick-simulator.sh` resolves an installed device so we stop recording three
different answers. Override with `SEKEBUN_SIMULATOR="iPhone 16 Pro"`.

**A green build is not evidence.** It does not prove inbox routing, persistence,
migration safety, or that a user flow works. Changed behaviour needs a model or UI test.

## Definition of done

A slice is done when:

- agreed acceptance criteria pass;
- test evidence or simulator screenshots are recorded in the PR;
- no unresolved P0/P1 review findings;
- a `docs/solutions/` entry exists if the work taught us something reusable;
- `.orchestration/state.json` reflects reality, including honest `remainingLimitations`.

That last point matters. The value of this repository's context is that it has been
honest about what was *not* verified. Keep it that way.

## Code style

23k lines of existing Swift set the convention. Match surrounding code: descriptive names
spelled out in full, no abbreviations, `// MARK:` sections in long files, and comments
that explain *why* rather than restate the code.

`.swiftlint.yml` is calibrated against the existing codebase, not against SwiftLint's
defaults, so it produces a short real list rather than thousands of warnings. It is
optional and **not** a CI gate — a drift alarm between two contributors, nothing more:

```bash
brew install swiftlint && swiftlint
```

## Things that will get a PR rejected

- A provider secret, a real farm record, a real person's name, or a production export.
- Deleting a legacy persisted enum case without a SwiftData migration and recovery plan.
- Silently defaulting to the first farm, crop, block, person, or counterparty (rule 6).
- Mutating `SourceEvidence` after creation (rule 4).
- A dashboard number that cannot be traced to confirmed records (rule 9).
- Hand-edited `project.pbxproj`.
