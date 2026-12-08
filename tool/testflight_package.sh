#!/usr/bin/env bash
set -euo pipefail

build_number=${1:?Supply a numeric build number}
marketing_version=${2:?Supply an iOS marketing version}
export_options=${3:?Supply the Xcode export options path}
profile_name=${APPLE_PROFILE_NAME:?Missing App Store profile name}
team_id=${APPLE_TEAM_ID:?Missing Apple Developer Team ID}
if [[ ! "$build_number" =~ ^[1-9][0-9]{0,3}$ || ! "$marketing_version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
  echo "::error::Supply a positive build number (up to four digits) and a dotted iOS marketing version."
  exit 1
fi
test -s "$export_options"

umask 077
work=$(mktemp -d "${RUNNER_TEMP:-/tmp}/block-battle-testflight.XXXXXX")
project=ios/Runner.xcodeproj/project.pbxproj
cp "$project" "$work/project.pbxproj"
cleanup() {
  cp "$work/project.pbxproj" "$project"
  rm -rf "$work"
}
trap cleanup EXIT

gem install --user-install --no-document xcodeproj --version 1.27.0
IOS_PROFILE_NAME="$profile_name" IOS_TEAM_ID="$team_id" ruby -rxcodeproj - <<'RB'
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

flutter build ipa --release --no-pub --build-name="$marketing_version" --build-number="$build_number" \
  --dart-define=BLOCK_BATTLE_TESTFLIGHT=true --export-options-plist "$export_options"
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
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")" = com.a7345678.blockbattle
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Info.plist")" = "$marketing_version"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Info.plist")" = "$build_number"
codesign --verify --deep --strict "$app"
printf 'Verified signed iOS %s (%s).\n' "$marketing_version" "$build_number"

if [[ "${UPLOAD_TO_TESTFLIGHT:-false}" != true ]]; then
  exit 0
fi

key_id=${APPLE_TEAM_API_KEY_ID:?Missing App Store Connect Team Key ID}
issuer=${APPLE_TEAM_API_ISSUER_ID:?Missing App Store Connect Team Issuer ID}
key_pem=${APPLE_TEAM_API_PRIVATE_KEY:?Missing App Store Connect Team private key}
if [[ ! "$key_id" =~ ^[A-Za-z0-9]{10}$ ]]; then
  echo "::error::Use the ten-character App Store Connect Team Key ID."
  exit 1
fi
export API_PRIVATE_KEYS_DIR="$work/keys"
mkdir -p "$API_PRIVATE_KEYS_DIR"
printf '%b\n' "$key_pem" > "$API_PRIVATE_KEYS_DIR/AuthKey_${key_id}.p8"
xcrun altool --upload-app --type ios --file "$ipa" --apiKey "$key_id" --apiIssuer "$issuer"
