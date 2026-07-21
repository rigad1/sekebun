#!/bin/zsh

set -euo pipefail

readonly XCODE_DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer"
readonly SIMULATOR_NAME="iPhone 15 Pro"
readonly SIMULATOR_DEVICE_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-15-Pro"
readonly SIMULATOR_RUNTIME="com.apple.CoreSimulator.SimRuntime.iOS-27-0"

export DEVELOPER_DIR="$XCODE_DEVELOPER_DIR"

matching_udids="$(
  xcrun simctl list devices available --json |
    jq -r \
      --arg runtime "$SIMULATOR_RUNTIME" \
      --arg name "$SIMULATOR_NAME" \
      '.devices[$runtime][] | select(.isAvailable == true and .name == $name) | .udid'
)"
matching_count="$(print -r -- "$matching_udids" | sed '/^$/d' | wc -l | tr -d ' ')"

if (( matching_count > 1 )); then
  print -u2 -- "More than one ${SIMULATOR_NAME} exists on iOS 27.0. Rename extras before building."
  exit 1
fi

simulator_udid="$matching_udids"

if [[ -z "$simulator_udid" ]]; then
  simulator_udid="$(
    xcrun simctl create \
      "$SIMULATOR_NAME" \
      "$SIMULATOR_DEVICE_TYPE" \
      "$SIMULATOR_RUNTIME"
  )"
fi

simulator_status="$(xcrun simctl list devices "$simulator_udid")"
if [[ "$simulator_status" != *"(Booted)"* ]]; then
  xcrun simctl boot "$simulator_udid"
fi

xcrun simctl bootstatus "$simulator_udid" -b
print -r -- "$simulator_udid"
