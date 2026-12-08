#!/usr/bin/env bash
set -euo pipefail

for value in APPLE_BUNDLE_ID APPLE_TEAM_ID APPLE_TEAM_API_KEY_ID APPLE_TEAM_API_ISSUER_ID APPLE_TEAM_API_PRIVATE_KEY APPLE_DISTRIBUTION_PRIVATE_KEY; do
  if [[ -z "${!value:-}" ]]; then
    echo "::error::Set $value in the iOS release job."
    exit 1
  fi
done

umask 077
state=$(mktemp -d "${RUNNER_TEMP:?}/apple-signing.XXXXXX")
keychain="$state/distribution.keychain-db"
this_dir=$(cd -- "$(dirname -- "$0")" && pwd)
trap 'bash "$this_dir/cleanup.sh" "$state"' EXIT
node "$this_dir/provision.mjs" "$state"

security cms -D -i "$state/app-store.mobileprovision" -o "$state/profile.plist"
python3 - "$state" <<'PY'
import datetime
import os
import pathlib
import plistlib
import sys
import uuid

state = pathlib.Path(sys.argv[1])
bundle = os.environ["APPLE_BUNDLE_ID"]
team = os.environ["APPLE_TEAM_ID"]
with (state / "profile.plist").open("rb") as stream:
    profile = plistlib.load(stream)
entitlements = profile["Entitlements"]
valid = (
    profile["TeamIdentifier"] == [team]
    and entitlements["application-identifier"].partition(".")[2] == bundle
    and entitlements.get("get-task-allow") is False
    and not profile.get("ProvisionedDevices")
    and not profile.get("ProvisionsAllDevices", False)
    and profile["ExpirationDate"] > datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    and (state / "distribution.cer").read_bytes() in profile["DeveloperCertificates"]
)
if not valid:
    sys.exit("The App Store profile does not match the team, Bundle ID, or distribution certificate.")
name = profile["Name"]
if "\n" in name or "\r" in name:
    sys.exit("Invalid App Store profile name.")
(state / "profile-name").write_text(name)
(state / "profile-id").write_text(str(uuid.UUID(profile["UUID"])))
with (state / "ExportOptions.plist").open("wb") as stream:
    plistlib.dump({
        "method": "app-store-connect",
        "destination": "export",
        "signingStyle": "manual",
        "teamID": team,
        "signingCertificate": "Apple Distribution",
        "provisioningProfiles": {bundle: name},
    }, stream)
PY

profile_root="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_root"
profile_path="$profile_root/$(cat "$state/profile-id").mobileprovision"
if [[ -e "$profile_path" ]]; then
  cmp -s "$state/app-store.mobileprovision" "$profile_path"
else
  printf '%s\n' "$profile_path" > "$state/installed-profile"
  install -m 600 "$state/app-store.mobileprovision" "$profile_path"
fi

p12_password=$(openssl rand -hex 24)
keychain_password=$(openssl rand -hex 24)
openssl x509 -inform DER -in "$state/distribution.cer" -out "$state/distribution.pem"
openssl pkcs12 -export -inkey "$state/distribution.key" -in "$state/distribution.pem" \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg SHA1 \
  -passout "pass:$p12_password" -out "$state/distribution.p12"
rm -f "$state/distribution.key"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$state/distribution.p12" -k "$keychain" -P "$p12_password" \
  -T /usr/bin/codesign -T /usr/bin/security
rm -f "$state/distribution.p12"
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null

python3 - "$keychain" <<'PY'
import shlex
import subprocess
import sys

existing = shlex.split(subprocess.check_output(["security", "list-keychains", "-d", "user"], text=True))
subprocess.run(["security", "list-keychains", "-d", "user", "-s", sys.argv[1], *existing], check=True)
PY
security find-identity -v -p codesigning "$keychain" | grep -q 'Apple Distribution'
printf 'profile_name=%s\nexport_options=%s\nstate_path=%s\ncleanup_script=%s\n' \
  "$(cat "$state/profile-name")" "$state/ExportOptions.plist" "$state" "$this_dir/cleanup.sh" >> "$GITHUB_OUTPUT"
trap - EXIT
