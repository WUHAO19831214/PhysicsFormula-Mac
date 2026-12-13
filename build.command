#!/bin/zsh
set -eu
cd "$(dirname "$0")"
app="物理公式.app"
flags=(-O)
case "${1:-}" in
  smoke) app=".build/Smoke.app"; flags=(-D SMOKE Tests/Smoke.swift) ;;
  screenshots) app=".build/Guide.app"; flags=(-D SMOKE -D SCREENSHOTS Tests/Guide.swift) ;;
  release) app="dist/物理公式.app" ;;
  "") ;;
  *) echo "Usage: ./build.command [smoke|screenshots|release]" >&2; exit 2 ;;
esac
out="$app/Contents"
mkdir -p "$out"/{MacOS,Resources}
swiftc -module-cache-path "$TMPDIR/PhysicsFormula-module-cache" -target arm64-apple-macosx13.0 "$flags[@]" Sources/*.swift -o "$out/MacOS/PhysicsFormula"
cp Info.plist "$out/"
cp -R Web config "$out/Resources/"
cp Artwork/AppIcon.icns LICENSE "$out/Resources/"
if [[ "$app" == .build/* ]]; then
  /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.PhysicsFormula.tests' "$out/Info.plist"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
