#!/bin/bash
# Construit build/Captures.app et « build/Désinstaller Captures.app ». Les arguments sont transmis à « swift build ».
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

# Le désinstalleur séparé : le même programme et le même identifiant, avec une autre icône.
separe="build/Désinstaller Captures.app"
rm -rf "$separe"; mkdir -p "$separe/Contents/MacOS" "$separe/Contents/Resources"
cp "$binaire" "$separe/Contents/MacOS/Captures"
cp "$app/Contents/Info.plist" "$separe/Contents/Info.plist"
plutil -replace CFBundleName -string "Désinstaller Captures" "$separe/Contents/Info.plist"
plutil -insert DesinstalleurSepare -bool YES "$separe/Contents/Info.plist"
plutil -remove CFBundleIconName "$separe/Contents/Info.plist"
swift Ressources/icone-desinstalleur.swift "$PWD/$app" build
iconutil --convert icns build/Icone.iconset --output "$separe/Contents/Resources/Icone.icns"
cp build/Captures.png "$separe/Contents/Resources/"

for a in "$app" "$separe"; do
  codesign --force --options runtime --sign "${SIGNATURE:--}" "$a"
  codesign --verify --strict "$a"
  echo "Prêt : $a"
done
