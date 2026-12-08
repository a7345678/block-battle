#!/usr/bin/env bash
set -euo pipefail

state=${1:-}
if [[ -z "$state" ]]; then exit 0; fi
if [[ "$(dirname -- "$state")" != "${RUNNER_TEMP:?}" || "$(basename -- "$state")" != apple-signing.* ]]; then
  echo "::error::Unexpected Apple signing temporary path."
  exit 1
fi
if [[ -f "$state/installed-profile" ]]; then
  rm -f -- "$(cat "$state/installed-profile")"
fi
security delete-keychain "$state/distribution.keychain-db" >/dev/null 2>&1 || true
rm -rf -- "$state"
