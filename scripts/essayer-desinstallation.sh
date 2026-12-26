#!/bin/bash
# Désinstalle l'app depuis ses réglages, puis compare le Mac avec son état d'avant l'installation.
# Sur la machine de GitHub seulement : il écrit dans /Applications et vide les réglages de l'app.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"; temporaire=$(mktemp -d)
swiftc Tests/Rendu/souris.swift -o build/souris
domaine=io.github.rnj-t.captures; installee=/Applications/Captures.app
images="$temporaire/Captures"; volume=/Volumes/CapturesEssai; attente="$HOME/Pictures/Captures en attente"
signature="$HOME/Library/Application Support/Captures-signature"
echouer() { echo "$1" >&2; exit 1; }
nommer() { build/souris nommer "$app" "$1"; sleep 0.6; }
compter() { { find "$1" -name '*.png' 2>/dev/null || true; } | wc -l | tr -d ' '; }
app=
trap 'screencapture -x "$sortie/desinstallation-fin.png" || true; [ -z "$app" ] || kill $app 2>/dev/null || true; hdiutil detach -force "$volume" >/dev/null 2>&1 || true' EXIT

# Les essais précédents ont laissé des traces : partir d'un Mac où l'app n'a jamais servi.
pkill -f "^$installee/Contents/MacOS/Captures" || true; sleep 1
rm -rf "$installee" "$HOME/Library/Application Support/Captures" "$HOME/Library/Logs/Captures.log" "$HOME/Library/Preferences/$domaine.plist"
rm -rf "$HOME/Library/Caches/$domaine" "$HOME/Library/HTTPStorages/$domaine" "$HOME/Library/Saved Application State/$domaine.savedState"
defaults delete $domaine 2>/dev/null || true
mkdir -p "$signature"; touch "$signature/temoin"
traces() { { find "$HOME/Library" /Applications -iname '*captures*' 2>/dev/null || true; } | sort; }
traces > "$temporaire/avant"
# Autorisations des autres apps, qui ne doivent pas changer.
autres() { for b in "/Library/Application Support/com.apple.TCC/TCC.db" "$HOME/Library/Application Support/com.apple.TCC/TCC.db"; do
  sudo sqlite3 "$b" "select service, client, auth_value from access where client != '$domaine' order by 1, 2" || echouer "Autorisations illisibles"
done; }
autres > "$temporaire/autres"; echo "Autorisations d'autres apps : $(wc -l < "$temporaire/autres" | tr -d ' ')"

installer() { # dossier des captures
  ditto build/Captures.app "$installee"
  defaults write $domaine dossier "$1/"; defaults write $domaine autorisationExpliquee -bool YES; defaults write $domaine teinte violet
  mkdir -p "$HOME/Library/Application Support/Captures"
  echo "{}" > "$HOME/Library/Application Support/Captures/textes.json"; echo essai >> "$HOME/Library/Logs/Captures.log"
  "$installee/Contents/MacOS/Captures" & app=$!; sleep 4
}
ouvrir() {
  build/souris eloigner; build/souris menu "$app" "$sortie/menu.png"; sleep 1.5
  nommer "Désinstaller"; sleep 0.8
}
desinstaller() {
  nommer "Désinstaller"
  for _ in $(seq 40); do [ -e "$installee" ] || break; sleep 0.5; done; sleep 2
  screencapture -x "$sortie/desinstallation-$1.png"
  [ ! -e "$installee" ] || echouer "L'app est restée dans Applications"
  kill -0 $app 2>/dev/null || echouer "L'app s'est arrêtée avant l'écran final"
  echo "Écran final : $(build/souris taille "$app" | tr '\n' ' ')"
  # Le fichier de l'app n'existe plus : macOS ne décrit plus ses boutons aux autres apps. L'essai lit donc l'écran.
  build/souris texte "$sortie/desinstallation-fin-$1.png" "Fermer" || echouer "Bouton « Fermer » illisible"
  sleep 3
  if kill -0 $app 2>/dev/null; then echouer "L'app tourne encore"; fi
  wait $app 2>/dev/null || true; app=
  traces > "$temporaire/apres"
  diff "$temporaire/avant" "$temporaire/apres" || echouer "Il reste des traces de l'app"
  diff "$temporaire/autres" <(autres) || echouer "Les autorisations d'autres apps ont changé"
  if defaults read $domaine >/dev/null 2>&1; then echouer "Il reste des réglages"; fi
  for base in "/Library/Application Support/com.apple.TCC/TCC.db" "$HOME/Library/Application Support/com.apple.TCC/TCC.db"; do
    n=$(sudo sqlite3 "$base" "select count(*) from access where client='$domaine'" 2>/dev/null || echo illisible)
    echo "  Autorisations restantes : $n"; [ "$n" = 0 ] || [ "$n" = illisible ] || echouer "Il reste une autorisation"
  done
}
remplir() { mkdir -p "$1"; for i in 1 2; do cp build/images/"$(ls build/images | grep png | head -1)" "$1/Capture 2026-12-2$i à 10.00.00.png"; done; }

remplir "$images"; cp "$images/Capture 2026-12-21 à 10.00.00.png" "$images/Vacances.png"
installer "$images"; ouvrir
screencapture -x "$sortie/desinstallation.png"
echo "Fenêtre : $(build/souris taille "$app" | tr '\n' ' ')"
nommer "Annuler"
[ -e "$installee" ] && [ "$(compter "$images")" = 3 ] || echouer "Annuler a supprimé quelque chose"
kill -0 $app; echo "Annuler : rien n'a changé"

ouvrir; nommer "Les garder"; desinstaller gardees
[ "$(compter "$images")" = 3 ] || echouer "Des captures ont disparu"
echo "Désinstallée en gardant les captures, aucune trace"

installer "$images"; ouvrir; desinstaller supprimees
[ "$(ls "$images")" = "Vacances.png" ] || echouer "Dossier inattendu : $(ls "$images")"
[ -e "$HOME/.Trash/Capture 2026-12-21 à 10.00.00.png" ] || echo "  Corbeille illisible depuis l'essai"
echo "Désinstallée avec les captures : l'autre image du dossier est restée"

hdiutil create -quiet -size 20m -fs HFS+ -volname CapturesEssai "$temporaire/disque.dmg"
hdiutil attach -quiet "$temporaire/disque.dmg"; remplir "$volume/Captures"; hdiutil detach -force -quiet "$volume"
remplir "$attente"; installer "$volume/Captures"; ouvrir; desinstaller debranche
[ ! -e "$attente" ] || echouer "Le dossier d'attente est resté"
hdiutil attach -quiet "$temporaire/disque.dmg"
[ "$(compter "$volume/Captures")" = 2 ] || echouer "Les captures du disque ont changé"
[ -e "$signature/temoin" ] || echouer "Le certificat a été touché"
echo "Disque débranché : ses captures sont restées, celles en attente sont à la corbeille"
