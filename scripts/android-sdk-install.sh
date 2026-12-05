#!/bin/sh
# Installs the Android SDK packages approved in TASK 008-B, after the user has read the licence.
# Run it yourself in Terminal.app:   sh scripts/android-sdk-install.sh
#
# Since cmdline-tools 24.0, `sdkmanager` is only a wrapper around the new Android CLI (`android sdk`),
# which has no `--licenses` step: it shows a notice that use is governed by the Android SDK licence.
# So this script shows you the licence first and continues only if you type "yes".
# --no-metrics: no usage data is sent to Google by these commands.
set -eu
. "$(cd "$(dirname "$0")" && pwd)/android-env.sh"
LIC="$HOME/Library/Caches/metro-pocket/android-licenses/android-sdk-license.txt"
echo "Licence: Android Software Development Kit License Agreement (id: android-sdk-license)"
echo "  Official text extracted from Google's SDK catalog: $LIC"
echo "  Also online: https://developer.android.com/studio/terms"
echo "  It applies to: platform-tools, build-tools;36.0.0, platforms;android-37.0, emulator,"
echo "                 system-images;android-36;default;x86_64 (and the cmdline-tools already installed)."
printf "Press Enter to read it (q to quit the viewer)... "; read -r _
less "$LIC"
printf 'Do you accept this licence? Type "yes" to install, anything else to stop: '
read -r ANSWER
[ "$ANSWER" = "yes" ] || { echo "Stopped. Nothing installed."; exit 1; }
mkdir -p "$ANDROID_HOME/licenses"
date -u +"%Y-%m-%dT%H:%M:%SZ android-sdk-license accepted by the user via scripts/android-sdk-install.sh" \
  >> "$HOME/Library/Caches/metro-pocket/android-licenses/acceptance.log"
RX0=$(netstat -ib -I en0 | awk 'NR==2{print $7}')
android --no-metrics sdk install \
  "platform-tools" "build-tools;36.0.0" "platforms;android-37.0" "emulator" "system-images;android-36;default;x86_64"
RX1=$(netstat -ib -I en0 | awk 'NR==2{print $7}')
echo "Received on en0 during install (approx., includes other traffic): $(( (RX1 - RX0) / 1000000 )) MB"
android --no-metrics sdk list 2>/dev/null | head -40
echo "DONE. Tell Claude the install finished."
