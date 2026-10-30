#!/usr/bin/env bash
set -euo pipefail
flutter create --project-name brainloop --org com.brainloop --platforms=android,ios,windows,macos .
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
