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
# L'icône en couches demande actool, fourni avec Xcode. Sans lui, l'app garde l'icône générique.
if xcrun --find actool >/dev/null 2>&1; then
  xcrun actool "$PWD/Ressources/Icone.icon" --compile "$PWD/$app/Contents/Resources" --app-icon Icone --include-all-app-icons \
    --platform macosx --target-device mac --minimum-deployment-target 26.0 --development-region fr \
    --output-partial-info-plist "$PWD/build/icone.plist" --output-format human-readable-text --errors --warnings
else
  echo "actool est absent : l'app est construite sans son icône." >&2
fi
plutil -replace CFBundleVersion -string "${NUMERO:-1}" "$app/Contents/Info.plist"
codesign --force --options runtime --sign "${SIGNATURE:--}" "$app"
codesign --verify --strict "$app"
echo "Prêt : $app"
