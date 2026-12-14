#!/usr/bin/env bash
set -euo pipefail

SOURCE="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png"
DEST="ios/Runner/Assets.xcassets/AppIcon.appiconset"
CONTENTS="$DEST/Contents.json"

test -s "$SOURCE"
test -s "$CONTENTS"
mkdir -p "$DEST"

# Flatten Android's adaptive icon artwork over an opaque VOX LIVE background.
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
BASE_ICON="$TEMP_DIR/vox-live-app-icon.png"
swift scripts/render-ios-app-icon.swift "$SOURCE" "$BASE_ICON"

# All pixel dimensions are derived from the standard iOS AppIcon set metadata.
# Use the existing VOX LIVE launcher artwork so iOS and Android share one brand mark.
while read -r file pixels; do
  [[ -n "$file" ]] || continue
  sips -s format png -z "$pixels" "$pixels" "$BASE_ICON" --out "$DEST/$file" >/dev/null
done <<'SIZES'
Icon-App-20x20@1x.png 20
Icon-App-20x20@2x.png 40
Icon-App-20x20@3x.png 60
Icon-App-29x29@1x.png 29
Icon-App-29x29@2x.png 58
Icon-App-29x29@3x.png 87
Icon-App-40x40@1x.png 40
Icon-App-40x40@2x.png 80
Icon-App-40x40@3x.png 120
Icon-App-60x60@2x.png 120
Icon-App-60x60@3x.png 180
Icon-App-76x76@1x.png 76
Icon-App-76x76@2x.png 152
Icon-App-83.5x83.5@2x.png 167
Icon-App-1024x1024@1x.png 1024
SIZES

python3 - "$CONTENTS" "$DEST" <<'PY'
import json
import os
import sys

contents_path, asset_dir = sys.argv[1:]
with open(contents_path, encoding="utf-8") as handle:
    manifest = json.load(handle)

missing = [
    item["filename"]
    for item in manifest.get("images", [])
    if item.get("filename") and not os.path.isfile(os.path.join(asset_dir, item["filename"]))
]
if missing:
    raise SystemExit("Missing iOS AppIcon images: " + ", ".join(missing))
print("Verified all iOS AppIcon images listed by Contents.json.")
PY
