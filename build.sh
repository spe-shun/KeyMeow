#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
xcodebuild -project "$root/KeyMeow.xcodeproj" -scheme KeyMeow \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$root/build/DerivedData" \
  CONFIGURATION_BUILD_DIR="$root/build" -quiet build
printf 'Built %s/build/KeyMeow.app\n' "$root"
