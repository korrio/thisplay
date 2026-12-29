#!/bin/bash
# Package a universal app as a DMG and a macOS installer. Publishing is a separate step.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' native/Info.plist)
mkdir -p build
work=$(mktemp -d "$PWD/build/release.XXXXXXXX")
stage="$work/stage"
app="$stage/thisplay.app"
out="$PWD/build/thisplay-$version-universal.dmg"
pkg="${out%.dmg}.pkg"
for artifact in "$out" "$pkg"; do
  if [ -e "$artifact" ]; then echo "$artifact already exists" >&2; exit 1; fi
done

bash scripts/build-thisplay.sh "$app"
overlay="$HOME/Library/Caches/thisplay/overlay.json"
flags=()
if [ -f "$overlay" ]; then flags=(-vfsoverlay "$overlay"); fi
compile() { xcrun swiftc ${flags[@]+"${flags[@]}"} "$@"; }
compile native/MeterChange.swift test/MeterChangeTests.swift -o "$work/test-changes"
"$work/test-changes"
for arch in x86_64 arm64; do
  compile -target "$arch-apple-macosx14.0" -O native/{Cat,Hardware,MeterChange,Preview}.swift -o "$work/app-$arch"
done

# Use the official standalone binaries and ship the corresponding Node license.
node_version=v24.24.0
for arch in arm64 x64; do
  file="node-$node_version-darwin-$arch.tar.gz"
  if [ ! -f "build/$file" ]; then
    curl --fail --location --retry 3 "https://nodejs.org/dist/$node_version/$file" -o "$work/$file"
    mv "$work/$file" "build/$file"
  fi
done
(cd build && shasum -a 256 -c - <<'SUMS'
a729e07b7a04780eaf657544ab0a6d6c25a64a06f835cbc4caf50d9fe4126e14  node-v24.24.0-darwin-arm64.tar.gz
584e8ea7a28ae61bd74d550c23883026b6febf7c0def35588a0ff62128875272  node-v24.24.0-darwin-x64.tar.gz
SUMS
)
for arch in arm64 x64; do
  base="node-$node_version-darwin-$arch"
  tar -xzf "build/$base.tar.gz" -C "$work" "$base/LICENSE" "$base/bin/node"
done
cp "$work/node-$node_version-darwin-arm64/LICENSE" "$app/Contents/Resources/Node-LICENSE"
lipo -create "$work/app-arm64" "$work/app-x86_64" -output "$app/Contents/MacOS/thisplay"
lipo -create "$work/node-$node_version-darwin-"{arm64,x64}/bin/node -output "$app/Contents/Helpers/node"
for binary in "$app/Contents/MacOS/thisplay" "$app/Contents/Helpers/node"; do
  lipo "$binary" -verify_arch arm64 x86_64
done
codesign --force -s - "$app/Contents/Helpers/node"
codesign --force -s - "$app"
codesign --verify --deep --strict "$app"
# Keep upgrades in /Applications, even if a separate user copy exists.
pkgbuild --analyze --root "$stage" "$work/components.plist"
/usr/libexec/PlistBuddy -c 'Set :0:BundleIsRelocatable false' "$work/components.plist"
pkgbuild --root "$stage" --component-plist "$work/components.plist" \
  --identifier local.thisplay.installer --version "$version" \
  --install-location /Applications --ownership recommended "$work/thisplay.pkg"
productbuild --package "$work/thisplay.pkg" "$pkg"
ln -s /Applications "$stage/Applications"
cp docs/Install.txt "$stage/Install.txt"
hdiutil create -quiet -format UDZO -fs HFS+ -volname "thisplay $version" -srcfolder "$stage" "$out"
hdiutil verify -quiet "$out"
(cd build && shasum -a 256 "$(basename "$out")" "$(basename "$pkg")" > SHA256SUMS.txt)
echo "$out"
echo "$pkg"
