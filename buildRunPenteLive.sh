#!/usr/bin/env bash
clear; printf '\e[3J';

set -euo pipefail

cd "$(dirname "$0")"

# The phone's ID stays in the local git config, never in the repo. Set it once with:
#   git config pente.deviceUdid <UDID from "xcrun devicectl list devices">
if ! DEVICE_UDID=$(git config pente.deviceUdid); then
    echo "No phone set. Run: git config pente.deviceUdid <UDID>" >&2
    exit 1
fi

if ! cmp -s Podfile.lock Pods/Manifest.lock; then
    echo "=== Installing pods ==="
    pod install --silent
fi

echo "=== Cleaning ==="
xcodebuild -workspace penteLive.xcworkspace -scheme test1 clean

echo "=== Building ==="
xcodebuild -workspace penteLive.xcworkspace -scheme test1 -destination "generic/platform=iOS" build

APP_DIR=$(xcodebuild -workspace penteLive.xcworkspace -scheme test1 -destination "generic/platform=iOS" -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/ CODESIGNING_FOLDER_PATH /{print $2}')
echo "Built at: $APP_DIR"

while true; do
    echo "Attempting iPhone install on $DEVICE_UDID"
    OUTPUT=$(xcrun devicectl device install app --device "$DEVICE_UDID" "$APP_DIR" 2>&1) || true
    echo "$OUTPUT"
    if [[ "$OUTPUT" == *"App installed"* ]]; then
        echo "Installation succeeded"
        if [ -f /Volumes/keysCertificatesStuff/token/refreshToken.sh ]; then
            sh /Volumes/keysCertificatesStuff/token/refreshToken.sh
        fi
        break
    fi
    echo "Installation failed — retrying in 5s"
    sleep 5
done
