#!/usr/bin/env bash
set -euo pipefail

output=docs/evidence/assignment-12.2/android
mkdir -p "$output"
cp assignment-12.2-version.png "$output/version-dev.png"
app=za.co.damiansalley.ronditrack_mobile

# Flutter's test driver can remove dev on exit. Reinstall its built APK,
# then install the other flavours on the same emulator.
adb install -r build/app/outputs/flutter-apk/app-dev-debug.apk
for flavor in staging prod; do
  flutter build apk --debug --target-platform android-x64 --flavor "$flavor"     --dart-define-from-file="config/$flavor.json"
  adb install -r "build/app/outputs/flutter-apk/app-$flavor-debug.apk"
done

for flavor in dev staging prod; do
  id="$app"
  if [[ "$flavor" != prod ]]; then id="$app.$flavor"; fi
  if ! adb shell pm path "$id" | grep '^package:' > /dev/null; then
    echo "Expected an installed APK for $id" >&2
    exit 1
  fi
  printf '%s
' "$id" >> "$output/installed-app-ids.txt"

  # Android's App info screen shows the real installed label and icon.
  adb shell am start -W -a android.settings.APPLICATION_DETAILS_SETTINGS     -d "package:$id"
  sleep 1
  adb exec-out screencap -p > "$output/$flavor-app-info.png"
  test -s "$output/$flavor-app-info.png"
done
