# Sekebun brand mark rollout

## Goal

Adopt the selected interwoven `S` as Sekebun's provisional brand mark with calm silver light and dark appearances, replacing the legacy carrot app icon and adding restrained in-app brand placements.

## Scope

- Add 1024 px default and dark app-icon artwork using one consistent `S` geometry.
- Add a reusable adaptive in-app brand-mark asset and SwiftUI component.
- Use the mark only where Sekebun itself is represented: AI/review state, chat identity, and product/about identity.
- Keep functional navigation and action symbols as SF Symbols.

## Constraints

- Preserve all existing user changes and product behavior.
- Respect light/dark appearance, Dynamic Type, VoiceOver, Reduce Transparency, and sufficient contrast.
- Do not launch Simulator; a generic iOS Simulator build is sufficient for this asset/component slice.
- Keep the visual treatment provisional and easy to replace after product validation.

## Verification

- Validate asset-catalog JSON and image dimensions.
- Generate the Xcode project.
- Build the Sekebun scheme for a generic iOS Simulator with code signing disabled.
- Run the repository privacy/release audit.

