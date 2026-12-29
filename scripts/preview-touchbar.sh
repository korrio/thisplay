#!/bin/bash
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$HOME/Library/Caches/thisplay"
mkdir -p "$dir"
bin="$dir/CodexBarPreview"
if [ "$#" -eq 0 ]; then
  if [ -d "$HOME/Applications/thisplay.app" ]; then
    open "$HOME/Applications/thisplay.app"
    exit 0
  fi
  pid=$(pgrep -f "^$bin " | head -1 || true)
  if [ -n "$pid" ]; then
    osascript -l JavaScript -e "ObjC.import('AppKit'); $.NSRunningApplication.runningApplicationWithProcessIdentifier($pid).activateWithOptions(2)"
    exit 0
  fi
fi
if [ "$root/native/MeterChange.swift" -nt "$bin" ] || [ "$root/native/Cat.swift" -nt "$bin" ] || [ ! -x "$bin" ] || [ "$root/native/Preview.swift" -nt "$bin" ] || [ "$root/native/Hardware.swift" -nt "$bin" ]; then
  # Some Command Line Tools upgrades leave two identical SwiftBridging maps.
  # Hide the older duplicate only for this compiler process.
  maps="$(xcode-select -p)/usr/include/swift"
  if [ -f "$maps/bridging.modulemap" ] && [ -f "$maps/module.modulemap" ] &&
      cmp -s <(grep -v '^//' "$maps/bridging.modulemap") <(grep -v '^//' "$maps/module.modulemap"); then
    : > "$dir/empty.map"
    node -e 'console.log(JSON.stringify({version:0,roots:[{type:"file",name:process.argv[1],"external-contents":process.argv[2]}]}))' \
      "$maps/module.modulemap" "$dir/empty.map" > "$dir/overlay.json"
    xcrun swiftc -vfsoverlay "$dir/overlay.json" "$root/native/Preview.swift" "$root/native/Hardware.swift" "$root/native/Cat.swift" "$root/native/MeterChange.swift" -o "$bin.new"
  else
    xcrun swiftc "$root/native/Preview.swift" "$root/native/Hardware.swift" "$root/native/Cat.swift" "$root/native/MeterChange.swift" -o "$bin.new"
  fi
  mv "$bin.new" "$bin"
fi
[ "${1:-}" = --build ] && exit 0
exec "$bin" "$(command -v node)" "$root/scripts/codex.js" "$@"
