#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-production}"
if [[ "$mode" != production && "$mode" != test ]]; then echo 'Uso: bash scripts/ios_build.sh production|test' >&2; exit 2; fi
export PAUSABOX_BUILD_MODE="$mode"
if [[ "$mode" == production && ! "${APP_STORE_BUILD_NUMBER:-}" =~ ^[1-9][0-9]*$ ]]; then echo 'Configura APP_STORE_BUILD_NUMBER con el numero siguiente en App Store Connect' >&2; exit 2; fi
python3 scripts/ios_prepare.py
flutter config --no-enable-swift-package-manager
flutter pub get
(cd ios && pod install --repo-update)
flutter analyze --no-pub --no-fatal-infos
if [[ "$mode" == "test" ]]; then
    flutter test --no-pub test/ios_release_config_test.dart test/premium_access_test.dart test/coartada_test.dart
else
    flutter test --no-pub
fi
if [[ -n "${CM_BUILD_DIR:-}" ]]; then xcode-project use-profiles; fi
args=(--release "--dart-define=PAUSABOX_IOS_TEST_ADS=$([[ "$mode" == test ]] && echo true || echo false)" "--dart-define=REWARDED_AD_UNIT_IOS=${REWARDED_AD_UNIT_IOS:-}" "--dart-define=PAUSABOX_INTERSTITIAL_IOS_ID=${PAUSABOX_INTERSTITIAL_IOS_ID:-}" "--dart-define=CANICAS_REWARDED_IOS_ID=${CANICAS_REWARDED_IOS_ID:-}" "--dart-define=GATE_INTERSTITIAL_IOS=${GATE_INTERSTITIAL_IOS:-}" "--dart-define=PAUSABOX_PRIVACY_URL=${PAUSABOX_PRIVACY_URL:-}" "--dart-define=PAUSABOX_IOS_PREMIUM_ID=${PAUSABOX_IOS_PREMIUM_ID:-pausabox_premium}")
if [[ -n "${PAUSABOX_TERMS_URL:-}" ]]; then args+=("--dart-define=PAUSABOX_TERMS_URL=$PAUSABOX_TERMS_URL"); fi
if [[ -n "${APP_STORE_BUILD_NUMBER:-}" ]]; then args+=("--build-number=$APP_STORE_BUILD_NUMBER"); fi
if [[ -n "${CM_BUILD_DIR:-}" ]]; then args+=("--export-options-plist=/Users/builder/export_options.plist"); fi
rm -rf build/ios/ipa
flutter build ipa "${args[@]}"
python3 scripts/ios_prepare.py --verify-ipa
