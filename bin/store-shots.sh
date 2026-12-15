#!/usr/bin/env bash
# Store screenshots on an iOS simulator (Prompts/02-SCREENSHOTS_HANDOFF.md).
# Usage: bin/store-shots.sh <simulator-udid> <lang: cs|en> [hold seconds]
set -euo pipefail
cd "$(dirname "$0")/.."
SIM=$1 LANG_CODE=$2 HOLD=${3:-4}
OUT=run/store-shots/ios69/$LANG_CODE
LOG=run/store-shots-$LANG_CODE.log
mkdir -p "$OUT"
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl spawn "$SIM" defaults write -g AppleLanguages "($LANG_CODE)"
xcrun simctl spawn "$SIM" defaults write -g AppleLocale "${LANG_CODE}_CZ"
xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
: > "$LOG"
flutter test integration_test/store_shots_test.dart -d "$SIM" \
  --dart-define=STORE_SHOTS=true --dart-define=TOUR_HOLD="$HOLD" > "$LOG" 2>&1 &
TEST=$!
seen=""
while kill -0 $TEST 2>/dev/null; do
  name=$(grep -oE 'SHOT [0-9a-z-]+' "$LOG" | tail -1 | cut -d' ' -f2 || true)
  if [ -n "$name" ] && [ "$name" != "$seen" ] && [ "$name" != done ]; then
    seen=$name
    sleep $((HOLD / 2))
    xcrun simctl io "$SIM" screenshot "$OUT/$name.png" >/dev/null 2>&1
    echo "shot $name"
  fi
  sleep 0.3
done
wait $TEST && echo "tour passed" || { echo "tour failed, see $LOG"; exit 1; }
