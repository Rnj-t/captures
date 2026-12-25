#!/bin/bash
# Construit build/Captures.app. Les arguments sont transmis à « swift build ».
# SIGNATURE : certificat à utiliser. Sans lui, la signature est « ad hoc » et l'app ne se met pas à jour.
# NUMERO : numéro de construction, qui dit quelle version est la plus récente.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product Captures "$@"
binaire="$(swift build -c release --show-bin-path "$@")/Captures"

app=build/Captures.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binaire" "$app/Contents/MacOS/Captures"
cp Ressources/Info.plist "$app/Contents/Info.plist"
cp Ressources/remplacer.sh "$app/Contents/Resources/"
plutil -replace CFBundleVersion -string "${NUMERO:-1}" "$app/Contents/Info.plist"
codesign --force --options runtime --sign "${SIGNATURE:--}" "$app"
codesign --verify --strict "$app"
echo "Prêt : $app"
