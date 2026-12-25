#!/bin/bash
# Construit build/Captures.app. Les arguments sont transmis à « swift build ».
# SIGNATURE : nom du certificat local. Sans lui, la signature est « ad hoc ».
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product Captures "$@"
binaire="$(swift build -c release --show-bin-path "$@")/Captures"

app=build/Captures.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binaire" "$app/Contents/MacOS/Captures"
cp Ressources/Info.plist "$app/Contents/Info.plist"
codesign --force --sign "${SIGNATURE:--}" "$app"
codesign --verify --strict "$app"
echo "Prêt : $app"
