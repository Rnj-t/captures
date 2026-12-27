#!/bin/bash
# Réunit l'app et son désinstalleur dans build/Captures.dmg. Les deux doivent déjà être construites et signées.
# Le Finder met la fenêtre en page. S'il ne répond pas, l'image disque reste utilisable, sans son décor.
set -euo pipefail
cd "$(dirname "$0")/.."
nom="Installer Captures"; volume="/Volumes/$nom"
[ ! -e "$volume" ] || { echo "Éjectez d'abord « $nom »." >&2; exit 1; }
travail=$(mktemp -d); contenu="$travail/contenu"; mkdir -p "$contenu/.fond"
disque=""
trap '[ -z "$disque" ] || hdiutil detach -force "$disque" >/dev/null 2>&1 || true; rm -rf "${travail:?}"' EXIT
for app in "Captures.app" "Désinstaller Captures.app"; do
  codesign --verify --strict "build/$app"
  ditto "build/$app" "$contenu/$app"
done
ln -s /Applications "$contenu/Applications"
swift Ressources/fond-installation.swift "$travail"
tiffutil -cathidpicheck "$travail/fond.png" "$travail/fond@2x.png" -out "$contenu/.fond/fond.tiff"

# Les outils échouent parfois quand macOS examine encore les fichiers : trois essais.
insister() { local n; for n in 1 2 3; do "$@" && return; sleep 5; done; return 1; }
insister hdiutil create -quiet -ov -volname "$nom" -srcfolder "$contenu" -fs HFS+ -format UDRW "$travail/brouillon.dmg"
insister hdiutil attach -readwrite -noautoopen "$travail/brouillon.dmg" > "$travail/disque"
disque=$(awk '/^\/dev\/disk/ { print $1; exit }' "$travail/disque")
[ -n "$disque" ] && [ -d "$volume" ] || { echo "L'image disque ne s'est pas ouverte." >&2; exit 1; }

mettre_en_page() {
  osascript - "$nom" <<'FINDER'
on run arguments
  with timeout of 60 seconds
    tell application "Finder"
      tell disk (item 1 of arguments)
        open
        set fenetre to container window
        set current view of fenetre to icon view
        set toolbar visible of fenetre to false
        set statusbar visible of fenetre to false
        -- 28 points de plus que le fond : la barre de titre.
        set bounds of fenetre to {200, 120, 840, 648}
        set options to icon view options of fenetre
        set arrangement of options to not arranged
        set icon size of options to 96
        set text size of options to 13
        set background picture of options to file ".fond:fond.tiff"
        set position of item "Captures.app" to {170, 110}
        set position of item "Applications" to {470, 110}
        set position of item "Désinstaller Captures.app" to {108, 392}
        update without registering applications
        delay 2
        close
      end tell
    end tell
  end timeout
end run
FINDER
}
insister mettre_en_page || echo "::warning::Le Finder n'a pas mis en page l'image disque."
# Le Finder écrit la mise en page un peu après.
for _ in $(seq 20); do [ -s "$volume/.DS_Store" ] && break; sleep 0.5; done
rm -rf "$volume/.fseventsd" "$volume/.Trashes" 2>/dev/null || true; sync
# macOS démonte parfois le volume sans pouvoir éjecter le disque, encore occupé. Réessayer sur le volume, déjà parti,
# échouerait toujours : on vise le disque. Tout est écrit par « sync » : l'éjection forcée, en dernier recours, ne perd rien.
ejecter() {
  local n
  for n in $(seq 12); do
    hdiutil detach "$disque" >/dev/null && return
    [ -e "$disque" ] || return 0
    sleep 5
  done
  echo "::warning::$disque est resté occupé : éjection forcée." >&2
  hdiutil detach -force "$disque" >/dev/null
}
ejecter; disque=""
insister hdiutil convert -ov "$travail/brouillon.dmg" -format UDZO -o build/Captures.dmg >/dev/null
hdiutil verify -quiet build/Captures.dmg || { echo "build/Captures.dmg est abîmée." >&2; exit 1; }
echo "Prêt : build/Captures.dmg ($(stat -f %z build/Captures.dmg) octets)"
