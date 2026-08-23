#!/bin/bash
# Print the name of the iPhone simulator to use for tests.
#
# Why this exists: the repository has referenced three different devices
# (iPhone 15 Pro in Scripts/ensure-ios27-simulator.sh, iPhone 16 Pro in AGENTS.md,
# iPhone 17 Pro in a recorded verification run). Two developers plus CI need one
# answer, and it has to degrade gracefully when a device is not installed.
#
# Override for a one-off run:
#   SEKEBUN_SIMULATOR="iPhone 17 Pro Max" Scripts/pick-simulator.sh
#
# Usage:
#   xcodebuild ... -destination "platform=iOS Simulator,name=$(Scripts/pick-simulator.sh)"

set -euo pipefail

if [[ -n "${SEKEBUN_SIMULATOR:-}" ]]; then
  printf '%s\n' "$SEKEBUN_SIMULATOR"
  exit 0
fi

# Preference order. Keep the newest Pro first; fall back down the list.
PREFERRED=(
  "iPhone 17 Pro"
  "iPhone 16 Pro"
  "iPhone 15 Pro"
  "iPhone 17"
  "iPhone 15"
)

available="$(xcrun simctl list devices available)"

for device in "${PREFERRED[@]}"; do
  # Anchor on "    Name (UDID)" so "iPhone 17 Pro" never matches "iPhone 17 Pro Max".
  if grep -qE "^[[:space:]]+${device} \(" <<<"$available"; then
    printf '%s\n' "$device"
    exit 0
  fi
done

# Nothing preferred is installed. Take any available iPhone rather than failing.
fallback="$(grep -oE '^[[:space:]]+iPhone [^(]+\(' <<<"$available" \
  | head -1 | sed -E 's/^[[:space:]]+//; s/ \($//')"

if [[ -z "$fallback" ]]; then
  echo "No iPhone simulator is available. Install one via Xcode > Settings > Components." >&2
  exit 1
fi

printf '%s\n' "$fallback"
