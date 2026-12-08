#!/usr/bin/env bash
set -euo pipefail

build_number=${1:?Supply a numeric build number}
if [[ ! "$build_number" =~ ^[1-9][0-9]{0,3}$ ]]; then
  echo "::error::Use a positive build number with up to four digits."
  exit 1
fi

required=(
  IOS_TESTFLIGHT_CERTIFICATE_BASE64
  IOS_TESTFLIGHT_CERTIFICATE_PASSWORD
  IOS_TESTFLIGHT_PROFILE_BASE64
  APP_STORE_CONNECT_KEY_ID
  APP_STORE_CONNECT_PRIVATE_KEY
)
missing=0
for variable in "${required[@]}"; do
  if [[ -z "${!variable:-}" ]]; then
    echo "::error::Missing Actions secret $variable"
    missing=1
  fi
done
if [[ "$missing" == 1 ]]; then
  exit 1
fi

umask 077
work=$(mktemp -d "${RUNNER_TEMP:-/tmp}/block-battle-testflight.XXXXXX")
keychain="$work/distribution.keychain-db"
profile_path=""
cleanup() {
  if [[ -n "$profile_path" ]]; then rm -f "$profile_path"; fi
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

printf '%s' "$IOS_TESTFLIGHT_CERTIFICATE_BASE64" | base64 -D > "$work/distribution.p12"
printf '%s' "$IOS_TESTFLIGHT_PROFILE_BASE64" | base64 -D > "$work/app-store.mobileprovision"
security cms -D -i "$work/app-store.mobileprovision" -o "$work/profile.plist"
python3 - "$work" <<'PY'
import datetime
import pathlib
import plistlib
import sys

work = pathlib.Path(sys.argv[1])
with (work / "profile.plist").open("rb") as stream:
    profile = plistlib.load(stream)
team = profile["TeamIdentifier"][0]
bundle = "com.a7345678.blockbattle"
entitlements = profile["Entitlements"]
valid = (
    profile["ExpirationDate"] > datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    and entitlements.get("application-identifier") == f"{team}.{bundle}"
    and entitlements.get("get-task-allow") is False
    and not profile.get("ProvisionedDevices")
    and not profile.get("ProvisionsAllDevices", False)
)
if not valid:
    sys.exit("Upload an unexpired App Store distribution profile for " + bundle)
(work / "team").write_text(team)
(work / "name").write_text(profile["Name"])
(work / "uuid").write_text(profile["UUID"])
with (work / "ExportOptions.plist").open("wb") as stream:
    plistlib.dump({
        "method": "app-store-connect",
        "destination": "export",
        "signingStyle": "manual",
        "teamID": team,
        "signingCertificate": "Apple Distribution",
        "provisioningProfiles": {bundle: profile["Name"]},
    }, stream)
PY

profile_root="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_root"
profile_path="$profile_root/$(cat "$work/uuid").mobileprovision"
install -m 600 "$work/app-store.mobileprovision" "$profile_path"

keychain_password=$(openssl rand -hex 24)
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/distribution.p12" -k "$keychain" \
  -P "$IOS_TESTFLIGHT_CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null
login_keychain=$(security default-keychain -d user | tr -d ' "')
security list-keychains -d user -s "$keychain" "$login_keychain"
security find-identity -v -p codesigning "$keychain" | grep -q 'Apple Distribution'

gem install --user-install --no-document xcodeproj --version 1.27.0
IOS_PROFILE_NAME=$(cat "$work/name") IOS_TEAM_ID=$(cat "$work/team") ruby -rxcodeproj - <<'RB'
project = Xcodeproj::Project.open('ios/Runner.xcodeproj')
runner = project.targets.find { |target| target.name == 'Runner' }
release = runner.build_configurations.find { |config| config.name == 'Release' }
release.build_settings.merge!(
  'CODE_SIGN_STYLE' => 'Manual',
  'CODE_SIGN_IDENTITY' => 'Apple Distribution',
  'CODE_SIGN_IDENTITY[sdk=iphoneos*]' => 'Apple Distribution',
  'DEVELOPMENT_TEAM' => ENV.fetch('IOS_TEAM_ID'),
  'PROVISIONING_PROFILE_SPECIFIER' => ENV.fetch('IOS_PROFILE_NAME')
)
project.save
RB

flutter build ipa --release --no-pub --build-name=1.0 --build-number="$build_number" \
  --dart-define=BLOCK_BATTLE_TESTFLIGHT=true --export-options-plist "$work/ExportOptions.plist"
ipas=(build/ios/ipa/*.ipa)
if [[ "${#ipas[@]}" != 1 || ! -s "${ipas[0]}" ]]; then
  echo "::error::Expected exactly one signed IPA."
  exit 1
fi
ipa=${ipas[0]}
unzip -q "$ipa" -d "$work/export"
app="$work/export/Payload/Runner.app"
test -s "$app/embedded.mobileprovision"
test -s "$app/PrivacyInfo.xcprivacy"
codesign --verify --deep --strict "$app"

if [[ ! "$APP_STORE_CONNECT_KEY_ID" =~ ^[A-Za-z0-9]{10}$ ]]; then
  echo "::error::The App Store Connect key ID must contain ten letters or digits."
  exit 1
fi
export API_PRIVATE_KEYS_DIR="$work/keys"
mkdir -p "$API_PRIVATE_KEYS_DIR"
# Match the PEM format used by the existing App Store Connect workflow.
printf '%b\n' "$APP_STORE_CONNECT_PRIVATE_KEY" > "$API_PRIVATE_KEYS_DIR/AuthKey_${APP_STORE_CONNECT_KEY_ID}.p8"
auth=(--apiKey "$APP_STORE_CONNECT_KEY_ID")
if [[ -n "${APP_STORE_CONNECT_ISSUER_ID:-}" ]]; then
  auth+=(--apiIssuer "$APP_STORE_CONNECT_ISSUER_ID")
fi
xcrun altool --upload-app --type ios --file "$ipa" "${auth[@]}"
