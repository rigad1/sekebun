#!/bin/zsh

set -euo pipefail

readonly XCODE_DEVELOPER_DIR="/Applications/Xcode-beta.app/Contents/Developer"
readonly REPOSITORY_ROOT="${0:A:h:h}"
readonly APP_GROUP="group.com.rigad.sekebun"

export DEVELOPER_DIR="$XCODE_DEVELOPER_DIR"
cd "$REPOSITORY_ROOT"

if rg --quiet --fixed-strings 'REPLACE_WITH_TEAM_ID' project.yml; then
  print -u2 -- "DEVELOPMENT_TEAM is still the placeholder in project.yml."
  print -u2 -- "Set your Apple Developer Team ID before verifying a release build."
  exit 1
fi

build_settings="$(
  xcodebuild \
    -scheme Sekebun \
    -configuration Debug \
    -destination "platform=iOS Simulator,name=$(Scripts/pick-simulator.sh)" \
    -showBuildSettings
)"

target_build_dir="$(
  print -r -- "$build_settings" |
    awk -F ' = ' '/^[[:space:]]*TARGET_BUILD_DIR = / { print $2; exit }'
)"
object_root="$(
  print -r -- "$build_settings" |
    awk -F ' = ' '/^[[:space:]]*OBJROOT = / { print $2; exit }'
)"

app_path="$target_build_dir/Sekebun.app"
extension_path="$app_path/PlugIns/SekebunShare.appex"

codesign --verify --deep --strict "$app_path"
codesign --verify --strict "$extension_path"

[[ "$(plutil -extract CFBundleIdentifier raw -o - "$app_path/Info.plist")" == "com.rigad.sekebun" ]]
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$extension_path/Info.plist")" == "com.rigad.sekebun.share" ]]
[[ "$(plutil -extract MinimumOSVersion raw -o - "$app_path/Info.plist")" == "18.0" ]]
[[ "$(plutil -extract UIDeviceFamily.0 raw -o - "$app_path/Info.plist")" == "1" ]]

app_simulated_entitlements="$(
  find "$object_root" \
    -path '*Debug-iphonesimulator*' \
    -name 'Sekebun.app-Simulated.xcent' \
    -print \
    -quit
)"
share_simulated_entitlements="$(
  find "$object_root" \
    -path '*Debug-iphonesimulator*' \
    -name 'SekebunShare.appex-Simulated.xcent' \
    -print \
    -quit
)"

for simulated_entitlements in \
  "$app_simulated_entitlements" \
  "$share_simulated_entitlements"; do
  if [[ -z "$simulated_entitlements" ]] || \
    ! plutil -p "$simulated_entitlements" | rg --quiet --fixed-strings "$APP_GROUP"; then
    print -u2 -- "Built simulated entitlements are missing $APP_GROUP."
    exit 1
  fi
done

print -- "PASS: App and Share Extension signatures verify."
print -- "PASS: Built bundle identifiers, iOS 18 minimum, and iPhone-only family verify."
print -- "PASS: Built app and Share Extension simulated entitlements contain $APP_GROUP."
