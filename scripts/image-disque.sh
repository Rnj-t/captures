#!/bin/bash
# Réunit l'app et son désinstalleur dans build/Captures.dmg. Les deux doivent déjà être construites et signées.
set -euo pipefail
cd "$(dirname "$0")/.."
contenu=$(mktemp -d); trap 'rm -rf "${contenu:?}"' EXIT
for app in "Captures.app" "Désinstaller Captures.app"; do
  codesign --verify --strict "build/$app"
  ditto "build/$app" "$contenu/$app"
done
ln -s /Applications "$contenu/Applications"
# L'outil échoue parfois quand macOS examine encore les fichiers : trois essais.
for essai in 1 2 3; do
  hdiutil create -quiet -ov -volname Captures -srcfolder "$contenu" -fs HFS+ -format UDZO build/Captures.dmg && break
  [ "$essai" -lt 3 ] || exit 1
  sleep 5
done
echo "Prêt : build/Captures.dmg ($(stat -f %z build/Captures.dmg) octets)"
