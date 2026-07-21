#!/bin/zsh

set -euo pipefail

readonly XCODE_DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer"
readonly REPOSITORY_ROOT="${0:A:h:h}"

export DEVELOPER_DIR="$XCODE_DEVELOPER_DIR"

cd "$REPOSITORY_ROOT"
"$REPOSITORY_ROOT/Scripts/ensure-ios27-simulator.sh" >/dev/null
xcodegen generate
xcodebuild \
  -scheme Sekebun \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=27.0' \
  build
