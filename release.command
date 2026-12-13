#!/bin/zsh
set -eu
cd "$(dirname "$0")"
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
name="PhysicsFormula-Mac-v$version-arm64.zip"
# Only tracked files go into the clean release directory.
mkdir -p dist .build
stage=$(mktemp -d .build/release.XXXXXX)
git archive HEAD | tar -x -C "$stage"
(
  cd "$stage"
  ./Tests/test.command
  ./build.command release
  cd dist
  ditto -c -k --norsrc --noextattr --keepParent 物理公式.app "$name"
  mkdir verify
  ditto -x -k "$name" verify
  codesign --verify --strict verify/物理公式.app
  test "$(lipo -archs verify/物理公式.app/Contents/MacOS/PhysicsFormula)" = arm64
  shasum -a 256 "$name" > "$name.sha256"
)
cp "$stage/dist/$name" "$stage/dist/$name.sha256" dist/
echo "dist/$name"
