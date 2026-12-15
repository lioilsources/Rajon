#!/usr/bin/env bash
# Raw gameplay video of the store tour on an iOS simulator
# (Prompts/03-VIDEO_HANDOFF.md). Recording starts at the title screen.
# Usage: bin/store-video.sh <simulator-udid> <lang: cs|en> [hold seconds]
set -euo pipefail
cd "$(dirname "$0")/.."
SIM=$1 LANG_CODE=$2 HOLD=${3:-2}
OUT=run/store-video
LOG=run/store-video-$LANG_CODE.log
RAW=$OUT/raw-$LANG_CODE.mp4
mkdir -p "$OUT"
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl spawn "$SIM" defaults write -g AppleLanguages "($LANG_CODE)"
xcrun simctl spawn "$SIM" defaults write -g AppleLocale "${LANG_CODE}_CZ"
xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
: > "$LOG"
flutter test integration_test/store_shots_test.dart -d "$SIM" \
  --dart-define=STORE_SHOTS=true --dart-define=TOUR_HOLD="$HOLD" > "$LOG" 2>&1 &
TEST=$!
until grep -q 'SHOT 00-title' "$LOG" || ! kill -0 $TEST 2>/dev/null; do sleep 0.2; done
rm -f "$RAW"
xcrun simctl io "$SIM" recordVideo --codec h264 --force "$RAW" > /dev/null 2>&1 &
REC=$!
# Marks: seconds from the start of the recording to each scene.
start=$(date +%s)
: > "$OUT/marks-$LANG_CODE.txt"
seen=""
while kill -0 $TEST 2>/dev/null; do
  name=$(grep -oE 'SHOT [0-9a-z-]+' "$LOG" | tail -1 | cut -d' ' -f2 || true)
  if [ -n "$name" ] && [ "$name" != "$seen" ]; then
    seen=$name
    echo "$(($(date +%s) - start)) $name" >> "$OUT/marks-$LANG_CODE.txt"
  fi
  sleep 0.3
done
kill -INT $REC 2>/dev/null || true
wait $REC 2>/dev/null || true
wait $TEST && echo "tour passed, $RAW" || { echo "tour failed, see $LOG"; exit 1; }
