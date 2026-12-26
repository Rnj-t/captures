#!/bin/bash
# Efface l'app comme si on l'avait jetée, puis nettoie avec le désinstalleur de l'image disque.
# Essaie aussi la désinstallation depuis l'app quand un élément refuse de partir.
# Sur la machine de GitHub seulement : il écrit dans /Applications et vide les réglages de l'app.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"; temporaire=$(mktemp -d)
swiftc Tests/Rendu/souris.swift -o build/souris
domaine=io.github.rnj-t.captures; installee=/Applications/Captures.app
images="$temporaire/Captures"; volume="/Volumes/Installer Captures"; separe="$volume/Désinstaller Captures.app"
echouer() { echo "$1" >&2; exit 1; }
nommer() { build/souris nommer "$app" "$1"; sleep 0.6; }
app=
trap 'screencapture -x "$sortie/desinstalleur-fin.png" || true; [ -z "$app" ] || kill $app 2>/dev/null || true; chflags -R nouchg "$installee" 2>/dev/null || true; hdiutil detach -force "$volume" >/dev/null 2>&1 || true' EXIT

nettoyer() {
  rm -rf "$installee" "$HOME/Library/Application Support/Captures" "$HOME/Library/Logs/Captures.log" "$HOME/Library/Preferences/$domaine.plist"
  rm -rf "$HOME/Library/Caches/$domaine" "$HOME/Library/HTTPStorages/$domaine" "$HOME/Library/Saved Application State/$domaine.savedState"
  defaults delete $domaine 2>/dev/null || true
}
pkill -f "^$installee/Contents/MacOS/Captures" || true; sleep 1; nettoyer
traces() { { find "$HOME/Library" /Applications -iname '*captures*' 2>/dev/null || true; } | sort; }
traces > "$temporaire/avant"
tcc="$HOME/Library/Application Support/com.apple.TCC/TCC.db"
autorisations() { sudo sqlite3 "$tcc" "select count(*) from access where client='$domaine'"; }

installer() {
  rm -rf "$images"; mkdir -p "$images"
  for i in 1 2; do cp build/images/"$(ls build/images | grep png | head -1)" "$images/Capture 2026-12-2$i à 10.00.00.png"; done
  cp "$images/Capture 2026-12-21 à 10.00.00.png" "$images/Vacances.png"
  ditto build/Captures.app "$installee"
  defaults write $domaine dossier "$images/"; defaults write $domaine autorisationExpliquee -bool YES
  mkdir -p "$HOME/Library/Application Support/Captures"
  echo "{}" > "$HOME/Library/Application Support/Captures/textes.json"; echo essai >> "$HOME/Library/Logs/Captures.log"
  "$installee/Contents/MacOS/Captures" & app=$!; sleep 4
}
fermee() {
  for _ in $(seq 10); do kill -0 $app 2>/dev/null || break; sleep 0.5; done
  if kill -0 $app 2>/dev/null; then echouer "Le programme tourne encore"; fi
  app=; sleep 1.5
}
lancer_separe() {
  open "$separe"
  # Sans l'accent : macOS l'écrit autrement dans le nom du processus.
  for _ in $(seq 20); do app=$(pgrep -f "installer Captures.app/Contents/MacOS/Captures" | head -1 || true); [ -z "$app" ] || break; sleep 0.5; done
  if [ -z "$app" ]; then ps -axo pid=,command= | grep -i "captures" | grep -v grep || true; echouer "Le désinstalleur ne s'est pas lancé"; fi
  sleep 3
}

echo "== Un élément refuse de partir"
installer; chflags -R uchg "$installee"
build/souris eloigner; build/souris menu "$app" "$sortie/menu.png"; sleep 1.5
nommer "Désinstaller"; nommer "Les garder"; nommer "Désinstaller"; sleep 6
build/souris texte "$sortie/desinstallation-incomplete.png" "Application" || echouer "Écran final illisible"
build/souris etat "$app" || true
nommer "Fermer"; fermee
[ -e "$installee/Contents/MacOS/Captures" ] || echouer "L'app verrouillée a été entamée"
[ ! -e "$HOME/Library/Application Support/Captures" ] || echouer "Les autres éléments devaient partir"
chflags -R nouchg "$installee"; nettoyer
echo "Désinstallation incomplète : l'app est restée entière, le reste est parti"

echo "== Désinstalleur séparé"
scripts/image-disque.sh
hdiutil attach -quiet -nobrowse build/Captures.dmg; ls -l "$volume"
installer; kill $app; wait $app 2>/dev/null || true; app=
lancer_separe; screencapture -x "$sortie/desinstalleur-refus.png"
nommer "Fermer"; fermee
[ -e "$installee" ] && [ -e "$HOME/Library/Application Support/Captures" ] || echouer "Le refus a supprimé quelque chose"
echo "App encore installée : le désinstalleur renvoie vers ses réglages"

rm -rf "$installee"
# Une autorisation de plus au nom de l'app, copiée d'une autre, pour vérifier qu'elle part sans l'app.
sudo sqlite3 "$tcc" "create temp table t as select * from access limit 1; update t set client='$domaine'; insert or replace into access select * from t;" || echo "  Autorisation d'essai refusée"
echo "  Autorisations avant : $(autorisations)"
lancer_separe; screencapture -x "$sortie/desinstalleur.png"; echo "Fenêtre : $(build/souris taille "$app" | tr '\n' ' ')"
nommer "Annuler"; fermee
[ "$(ls "$images" | wc -l | tr -d ' ')" = 3 ] && [ -e "$HOME/Library/Logs/Captures.log" ] || echouer "Annuler a supprimé quelque chose"
echo "Annuler : rien n'a changé"

lancer_separe; nommer "Désinstaller"; sleep 6
build/souris etat "$app" || true
build/souris texte "$sortie/desinstalleur-fini.png" "Fermer" || echouer "Bouton « Fermer » illisible"
fermee
diff "$temporaire/avant" <(traces) || echouer "Il reste des traces"
if defaults read $domaine >/dev/null 2>&1; then echouer "Il reste des réglages"; fi
[ "$(autorisations)" = 0 ] || echouer "Il reste une autorisation"
[ "$(ls "$images")" = "Vacances.png" ] || echouer "Dossier inattendu : $(ls "$images")"
hdiutil detach -quiet "$volume" || echouer "L'image disque ne s'éjecte pas"
echo "Désinstalleur séparé : aucune trace, l'autre image est restée, l'image disque est éjectée"
