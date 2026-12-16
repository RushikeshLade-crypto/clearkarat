#!/usr/bin/env bash
# Generates Android/iOS project folders, adds permissions, installs packages and runs tests.
set -euo pipefail
cd "$(dirname "$0")"
flutter create . --project-name clearkarat --org com.clearkarat --platforms=android,ios
rm -f test/widget_test.dart   # template test for the counter app
dart run tool/setup_platforms.dart
flutter pub get
flutter analyze || true
flutter test
echo "Done. Start the API on your laptop, then:  flutter run"
