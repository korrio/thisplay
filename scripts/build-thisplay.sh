#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir="$HOME/Library/Caches/thisplay"
bash scripts/preview-touchbar.sh --build
work=$(mktemp -d "$dir/build.XXXXXXXX")
app="$work/thisplay.app"
dest="${1:-$HOME/Applications/thisplay.app}"
mkdir -p "$app/Contents/"{MacOS,Resources,Helpers} "$work/thisplay.iconset" "$(dirname "$dest")"
flags=()
if [ -f "$dir/overlay.json" ]; then flags=(-vfsoverlay "$dir/overlay.json"); fi
xcrun swiftc ${flags[@]+"${flags[@]}"} native/Icon.swift -o "$work/icon"
"$work/icon" "$work/thisplay.iconset"
iconutil -c icns "$work/thisplay.iconset" -o "$app/Contents/Resources/thisplay.icns"
cp native/Info.plist "$app/Contents/"
cp "$dir/CodexBarPreview" "$app/Contents/MacOS/thisplay"
node=$(node -p 'process.execPath')
if otool -L "$node" | tail -n +2 | grep -Ev '^[[:space:]]+(/usr/lib/|/System/Library/)' >/dev/null ||
   [ ! -f "$(dirname "$node")/../LICENSE" ]; then
  echo "Use a standalone Node.js distribution with its LICENSE (for example, via nvm)." >&2
  exit 1
fi
cp "$node" "$app/Contents/Helpers/node"
cp "$(dirname "$node")/../LICENSE" "$app/Contents/Resources/Node-LICENSE"
cp native/Assets/aquario.png native/Assets/TouchGPT.png native/Assets/touchGPT-*.png native/Assets/thisplay-{Rainbow,Mint,Pastel}.png scripts/codex.js LICENSE "$app/Contents/Resources/"
codesign --force -s - "$app/Contents/Helpers/node"
codesign --force -s - "$app"
codesign --verify --deep --strict "$app"
if [ -e "$dest" ]; then
  [ "$(defaults read "$dest/Contents/Info" CFBundleIdentifier)" = local.thisplay.app ] || exit 1
  mv "$dest" "$work/Previous.app"
fi
mv "$app" "$dest"
echo "$dest"
