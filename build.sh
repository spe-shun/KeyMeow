#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
xcodebuild -project "$root/KeyRibbon.xcodeproj" -scheme KeyRibbon \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$root/build/DerivedData" \
  CONFIGURATION_BUILD_DIR="$root/build" -quiet build
printf 'Built %s/build/KeyRibbon.app\n' "$root"
