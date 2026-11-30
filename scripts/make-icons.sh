#!/bin/bash
# Renders the primary icon (heart) and the alternate icons (rings, loops) into the asset catalog.
set -euo pipefail
cd "$(dirname "$0")/.."
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
A=App/Resources/Assets.xcassets
TMP=$(mktemp -d)
render() { # figure, appiconset
  python3 scripts/make-icon.py "$1" > "$TMP/$1.html"
  mkdir -p "$A/$2.appiconset"
  "$CHROME" --headless=new --hide-scrollbars --window-size=1024,1024 --screenshot="$TMP/$1.png" "file://$TMP/$1.html" 2>/dev/null
  python3 -c "from PIL import Image; Image.open('$TMP/$1.png').convert('RGB').save('$A/$2.appiconset/icon-1024.png')"
  cat > "$A/$2.appiconset/Contents.json" <<JSON
{ "images" : [ { "filename" : "icon-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" } ], "info" : { "author" : "xcode", "version" : 1 } }
JSON
  echo "rendered $2"
}
render heart AppIcon
render rings AppIcon-Rings
render loops AppIcon-Loops
