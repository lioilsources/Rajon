#!/usr/bin/env bash
# Screenshots of an integration tour on an iOS simulator: each `SHOT <name>` line becomes <out>/<name>.png.
# Usage: bin/tour-shots.sh <simulator-udid> <integration_test/x_test.dart> <out dir> [hold seconds]
# CLEAN=1 hides the debug panel (as in store shots), so messages under it show.
set -euo pipefail
cd "$(dirname "$0")/.."
SIM=$1 TEST_FILE=$2 OUT=$3 HOLD=${4:-2}
LOG=$OUT/tour.log
mkdir -p "$OUT"
xcrun simctl boot "$SIM" 2>/dev/null || true
: > "$LOG"
flutter test "$TEST_FILE" -d "$SIM" --dart-define=TOUR_HOLD="$HOLD" --dart-define=STORE_SHOTS="${CLEAN:+true}" > "$LOG" 2>&1 &
TEST=$!
seen=""
while kill -0 $TEST 2>/dev/null; do
  name=$(grep -oE 'SHOT [0-9a-z-]+' "$LOG" | tail -1 | cut -d' ' -f2 || true)
  if [ -n "$name" ] && [ "$name" != "$seen" ]; then
    seen=$name
    sleep $((HOLD / 2))
    xcrun simctl io "$SIM" screenshot "$OUT/$name.png" >/dev/null 2>&1
    echo "shot $name"
  fi
  sleep 0.3
done
wait $TEST && echo "tour passed" || { echo "tour failed, see $LOG"; exit 1; }
