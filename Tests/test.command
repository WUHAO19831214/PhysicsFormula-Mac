#!/bin/zsh
set -eu
cd "$(dirname "$0")"/..
mkdir -p .build
swiftc -module-cache-path "$TMPDIR/PhysicsFormula-module-cache" Sources/{Formula,Storage,Typeset,Readback,Import,WordImport,Shortcuts,Fonts,Numbering}.swift Tests/main.swift -o .build/test
.build/test "$@"
