# Sekebun

<p align="center">
  <img src="Sekebun/Resources/Brand/sekebun-golden-carrot-logo-v1.png" width="128" alt="Sekebun logo">
</p>

<p align="center">
  <strong>A calm operating memory for a smallholder farm owner.</strong><br>
  Turn field messages, photos, receipts, and documents into evidence-backed oil-palm and durian decisions.
</p>

<p align="center">
  <img alt="iOS 18+" src="https://img.shields.io/badge/iOS-18%2B-000000?logo=apple">
  <img alt="Swift 5" src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-0D96F6">
  <img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-2EA44F">
</p>

<p align="center">
  <img src="docs/screenshots/today.png" width="30%" alt="Sekebun Today dashboard">
  &nbsp;
  <img src="docs/screenshots/farm.png" width="30%" alt="Sekebun farm detail">
  &nbsp;
  <img src="docs/screenshots/capture.png" width="30%" alt="Sekebun AI-assisted capture flow">
</p>

## Why Sekebun

Smallholder farms already generate valuable data, but it often lives in chat messages, camera rolls, paper receipts, documents, and memory. Sekebun meets the owner where the work already happens. It accepts unstructured evidence, proposes structured outcomes, and keeps the owner in control of every confirmed record.

The product direction is intentionally narrow: oil palm first and durian second. The goal is one calm, native place to understand what needs attention, what was harvested or sold, which payments are outstanding, where costs are rising, and what evidence supports each number.

## Current direction

The checked-in app is a working prototype and still contains legacy four-crop synthetic fixtures. The active beta plan removes rice and coffee from normal product behavior while preserving old persisted values safely. Routing integrity, filed-only evidence, stable farm blocks, and a secure AI backend are planned before external TestFlight use.

Start with [STRATEGY.md](STRATEGY.md), then see the [documentation map](docs/README.md) and [August TestFlight plan](docs/releases/2026-08-testflight.md). If you are going to contribute code, read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md) first.

## The core loop

```mermaid
flowchart LR
    A["Capture or share<br>text, photo, receipt"] --> B["AI extracts<br>structured proposals"]
    B --> C["Farmer reviews<br>confidence and evidence"]
    C --> D["Confirmed activity<br>updates farm records"]
    D --> E["Dashboards, seasons,<br>cash flow, and chat"]
```

1. **Capture anything.** Paste field notes, choose an image, or send content through the iOS share extension.
2. **Watch it become structured.** The OpenAI Responses API extracts one or more typed activities using a strict JSON schema.
3. **Review before writing.** Sekebun shows the original evidence and a proposed record. Extraction never silently creates a farm record.
4. **See the farm change.** A confirmed activity participates in farm history, analytics, attention rules, and farm-aware chat.

Without an API key, bundled deterministic fixtures keep the complete review flow demoable offline.

## What is included

- Native SwiftUI interface for iPhone with light and dark appearance
- SwiftData models for farms, crops, source evidence, extraction drafts, activities, and confirmation receipts
- Multi-crop operational dashboard with attention items, season bands, and monthly cash flow
- Crop-level history, performance summaries, evidence trails, and field context
- Text and image intake with a visual extraction flow
- Share extension for moving field evidence into the inbox
- Strict structured extraction through the OpenAI Responses API
- Human confirmation and idempotency safeguards before records are committed
- Farm-aware conversational answers with a local rules fallback
- Deterministic, explicitly synthetic demo data and UI tests

## Architecture

```text
Sekebun/
├── Models/             SwiftData domain and trust models
├── Services/           extraction, analytics, rules, fixtures, secure key storage
├── Views/
│   ├── Capture/        evidence intake and extraction theater
│   ├── Review/         proposal verification and confirmation
│   ├── Today/          attention, seasons, and financial summary
│   ├── Kebun/          farm and crop detail
│   ├── Inbox/          pending and confirmed proposals
│   └── Chat/           farm-context questions and answers
├── Resources/          brand assets and synthetic fixtures
SekebunShare/           iOS share extension
Shared/                 app-group inbox contract
SekebunTests/           trust and domain invariants
SekebunUITests/         end-to-end demo flows
```

Source evidence and extraction drafts are stored separately from confirmed activities. A confirmation receipt prevents the same proposal from being committed twice.

## Run locally

Requirements:

- macOS with Xcode 26 or newer (iOS 18+ SDK)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.42 or newer — `brew install xcodegen`
- [ripgrep](https://github.com/BurntSushi/ripgrep) and [jq](https://jqlang.github.io/jq/) for the repository scripts — `brew install ripgrep jq`
- An iPhone Simulator
- Optional: an OpenAI API key for live extraction and chat

```bash
git clone https://github.com/rixanger/sekebun.git
cd sekebun
xcodegen generate
open Sekebun.xcodeproj
```

Choose the **Sekebun** scheme and run it on an iPhone Simulator.

`Sekebun.xcodeproj` is generated from `project.yml` and is not tracked by Git. Run
`xcodegen generate` after cloning and after any change to the file list.

For live AI features, open Settings inside the app and save a key. It is stored in the iOS Keychain. You can also create a local ignored config:

```bash
cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
```

Then set `OPENAI_API_KEY` in that local file. Never commit it.

## Build from the command line

```bash
xcodegen generate
xcodebuild \
  -project Sekebun.xcodeproj \
  -scheme Sekebun \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Run the tests against an installed simulator:

```bash
xcodebuild \
  -project Sekebun.xcodeproj \
  -scheme Sekebun \
  -destination "platform=iOS Simulator,name=$(Scripts/pick-simulator.sh)" \
  test
```

## Data and privacy

- All checked-in farm records, people, images, and locations are synthetic.
- API requests use `store: false`.
- Original evidence remains visible so extracted values can be audited.
- API keys are not logged and the local secrets file is ignored by Git.
- This is a prototype. A production deployment should proxy OpenAI requests through a controlled backend rather than distribute a provider key in a client app.

See [SECURITY.md](SECURITY.md) for responsible disclosure and deployment notes.

## Status

Sekebun is an experimental prototype, not production farm-accounting software. The current build focuses on the smallest trustworthy loop from field evidence to a useful, reviewable farm record.

## License

Released under the [MIT License](LICENSE).
