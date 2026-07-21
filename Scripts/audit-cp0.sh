#!/bin/zsh

set -euo pipefail

readonly REPOSITORY_ROOT="${0:A:h:h}"
readonly HISTORICAL_PRODUCT_NAME='na''di'
readonly APP_GROUP="group.com.example.sekebun"

cd "$REPOSITORY_ROOT"

if rg \
  --files-with-matches \
  --hidden \
  --glob '!.git/**' \
  --ignore-case \
  "$HISTORICAL_PRODUCT_NAME" \
  .; then
  print -u2 -- "Historical product naming remains in the repository."
  exit 1
fi

secret_files="$(
  rg --files-with-matches \
    --hidden \
    --glob '!.git/**' \
    --glob '!Config/Secrets.xcconfig' \
    'sk-(proj-)?[A-Za-z0-9_-]{16,}' \
    . || true
)"

if [[ -n "$secret_files" ]]; then
  print -u2 -- "A possible OpenAI API key appears in:"
  print -u2 -r -- "$secret_files"
  exit 1
fi

if ! git check-ignore --quiet Config/Secrets.xcconfig; then
  print -u2 -- "Config/Secrets.xcconfig is not ignored by Git."
  exit 1
fi

if git ls-files --error-unmatch Config/Secrets.xcconfig >/dev/null 2>&1; then
  print -u2 -- "Config/Secrets.xcconfig is tracked by Git."
  exit 1
fi

for entitlements_path in \
  Sekebun/Sekebun.entitlements \
  SekebunShare/SekebunShare.entitlements; do
  if ! plutil -p "$entitlements_path" | rg --quiet --fixed-strings "$APP_GROUP"; then
    print -u2 -- "The App Group is missing from $entitlements_path."
    exit 1
  fi
done

if ! rg --quiet --fixed-strings 'OPENAI_API_KEY: "$(OPENAI_API_KEY)"' project.yml; then
  print -u2 -- "Info.plist API-key substitution is not declared in project.yml."
  exit 1
fi

print -- "PASS: The repository contains no historical product naming."
print -- "PASS: No OpenAI-style secret was found outside the ignored local config."
print -- "PASS: Config/Secrets.xcconfig is ignored and untracked."
print -- "PASS: App and Share Extension declare $APP_GROUP."
print -- "PASS: project.yml wires the local API-key setting into Info.plist."
