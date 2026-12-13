#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
swift -module-cache-path "$TMPDIR/PhysicsFormula-module-cache" Artwork/icon.swift
iconutil -c icns .build/AppIcon.iconset -o Artwork/AppIcon.icns
cp .build/AppIcon.iconset/icon_128x128@2x.png docs/images/icon.png
