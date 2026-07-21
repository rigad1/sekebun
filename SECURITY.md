# Security

## Reporting a vulnerability

Please open a private security advisory in the GitHub repository rather than a public issue. Include reproduction steps, affected versions, and the impact you observed.

## Prototype boundaries

Sekebun is a prototype and is not intended to store production farm, identity, payment, or credential data without additional hardening.

The demo supports direct OpenAI API access from the iOS client. Keys entered in the app are stored in the iOS Keychain and local build keys belong only in the ignored `Config/Secrets.xcconfig` file. For production, route model requests through an authenticated backend with per-user authorization, rate limits, key rotation, audit logging, and data-retention controls.

Before a production release, also replace the example bundle and app-group identifiers, configure your own signing team, review App Transport Security and entitlements, and complete a privacy and threat-model review.
