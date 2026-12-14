#!/bin/sh
# Renders the icon SVGs to PNG with headless Chrome (ImageMagick draws SVG gradients wrongly).
# Usage: tool/icon/render.sh <scratch dir for the Chrome profile>
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out="$here/../../assets/icon"
prof="$1/chrome-icon-profile"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
mkdir -p "$out"
for name in icon background foreground; do
  bg=""
  [ "$name" = foreground ] && bg="--default-background-color=00000000"
  timeout 60 "$chrome" --headless --disable-gpu --user-data-dir="$prof" --hide-scrollbars $bg \
    --window-size=1024,1024 --screenshot="$out/$name.png" "file://$here/$name.svg" 2>/dev/null
done
