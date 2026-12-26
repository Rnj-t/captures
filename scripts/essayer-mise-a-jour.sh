#!/bin/bash
# Essaie le remplacement de l'app par elle-même, sur la machine de GitHub seulement : il écrit dans /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
app="/Applications/Captures.app"
essai=$(mktemp -d)
dossier="$essai/mises-a-jour"
mkdir "$dossier"
journal="$HOME/Library/Logs/Captures.log"
exigence() { codesign -d -r- "$app" 2>/dev/null; }
numero() { plutil -extract CFBundleVersion raw "$app/Contents/Info.plist"; }
processus() { pgrep -f "^$app/Contents/MacOS/Captures"; }
# Copie l'app construite sous un autre numéro. Avec « casse », elle s'arrête dès le lancement.
preparer() {
  local copie="$essai/$1/Captures.app"
  mkdir "$essai/$1"
  ditto build/Captures.app "$copie"
  plutil -replace CFBundleVersion -string "$1" "$copie/Contents/Info.plist"
  if [ "${2:-}" = casse ]; then cp /usr/bin/false "$copie/Contents/MacOS/Captures"; fi
  codesign --force --options runtime --sign "$SIGNATURE" "$copie"
}
remplacer() {
  local pid
  pid=$(processus)
  kill -TERM "$pid"
  Ressources/remplacer.sh "$pid" "$app" "$essai/$1/Captures.app" "$dossier" "$1"
}
trap 'screencapture -x build/rendu/maj-fin.png || true; echo "Journal :"; tail -30 "$journal"; pkill -f "^$app/Contents/MacOS/Captures" || true' EXIT

preparer 1001; preparer 1002; preparer 1003 casse
ditto "$essai/1001/Captures.app" "$app"
avant=$(exigence)
grep -q 'certificate' <<< "$avant"
open "$app"; sleep 4

remplacer 1002
[ "$(numero)" = 1002 ]
# Même identité : macOS garde les autorisations, et la prochaine mise à jour sera acceptée.
[ "$(exigence)" = "$avant" ]
codesign --verify --strict -R="${avant#*=> }" "$app"
processus
[ ! -e "$dossier/refusee" ]
[ ! -e "$dossier/precedente" ]
echo "Mise à jour réussie, même signature"

if remplacer 1003; then echo "La version cassée aurait dû être refusée." >&2; exit 1; fi
sleep 3
[ "$(numero)" = 1002 ]
[ "$(cat "$dossier/refusee")" = 1003 ]
processus
echo "Retour arrière réussi"

# --- Le parcours, vu et cliqué comme par l'utilisateur, avec de vrais remplacements.
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
domaine=io.github.rnj-t.captures
reel="$HOME/Library/Application Support/Captures/mises-a-jour"
rm -rf "$reel"
defaults write $domaine autorisationExpliquee -bool YES; defaults write $domaine airdropProposee -bool YES
defaults write $domaine coin basDroite
for cle in majAnnoncee majAttendue majNouveautes; do defaults delete $domaine $cle 2>/dev/null || true; done
trap 'screencapture -x "$sortie/maj-fin.png" || true; echo "Journal :"; tail -30 "$journal"; pkill -f "^$app/Contents/MacOS/Captures" || true; for cle in majAnnoncee majAttendue majNouveautes coin; do defaults delete $domaine $cle 2>/dev/null || true; done' EXIT
# L'outil écrit « \' » pour une apostrophe.
textes() { { build/souris etat "$(processus)" 2>/dev/null || true; } | sed "s/\\\\'/'/g"; }
echouer() { echo "$1" >&2; textes >&2; exit 1; }
lit() { [[ "$(textes)" == *"$1"* ]]; }
attendre() { for _ in $(seq "${2:-20}"); do if lit "$1"; then return; fi; sleep 0.5; done; echouer "Texte attendu, absent : $1"; }
nommer() { build/souris nommer "$(processus)" "$1" || echouer "Bouton absent : $1"; sleep 0.8; }
bouton() { build/souris annuler "$(processus)" || echouer "Pas de message près de la capsule"; sleep 1.5; }
reglages() { build/souris eloigner; build/souris menu "$(processus)" "$sortie/menu.png"; sleep 1.5; }
# Décrit une version comme GitHub, avec un fichier de ce Mac. Une empreinte fausse imite un fichier abîmé.
publier() {
  ditto -c -k --keepParent "$essai/$1/Captures.app" "$essai/$1.zip"
  local empreinte=${2:-$(shasum -a 256 "$essai/$1.zip" | cut -d' ' -f1)}
  cat > "$essai/$1.json" <<JSON
{"tag_name":"v0.1.0-$1","body":"- Premier essai de nouveauté\n- Second essai de nouveauté\n\nPour installer : rien.",
 "assets":[{"name":"Captures.zip","size":$(stat -f %z "$essai/$1.zip"),"browser_download_url":"file://$essai/$1.zip","digest":"sha256:$empreinte"}]}
JSON
}
relancer() {
  pkill -f "^$app/Contents/MacOS/Captures"; for _ in $(seq 20); do processus >/dev/null || break; sleep 0.5; done
  build/souris eloigner; open "$app" --args -essaiPublication "$essai/$1.json"
  for _ in $(seq 20); do processus >/dev/null && break; sleep 0.5; done
}
preparer 1004; preparer 1005 casse; preparer 1006
publier 1004; publier 1005; publier 1006 "$(printf '0%.0s' $(seq 64))"

relancer 1004
attendre "Mise à jour disponible"; sleep 0.6; screencapture -x "$sortie/maj-annonce.png"
[ ! -e "$reel/nouvelle" ] || echouer "Téléchargée sans un clic"
bouton
attendre "Version 0.1.0 (1004) disponible"; attendre "Premier essai de nouveauté"; attendre "Vous utilisez la version 0.1.0 (1002)"
screencapture -x "$sortie/maj-disponible.png"
nommer "=Plus tard"; screencapture -x "$sortie/maj-reglages.png"
nommer "Mettre à jour…"; nommer "=Mettre à jour"
attendre "Captures va se fermer" 60; screencapture -x "$sortie/maj-prete.png"
[ "$(numero)" = 1002 ] || echouer "Remplacée sans un clic"
nommer "=Plus tard"; nommer "Relancer…"; nommer "=Relancer maintenant"
for _ in $(seq 60); do [ "$(numero 2>/dev/null || true)" = 1004 ] && processus >/dev/null && break; sleep 0.5; done
[ "$(numero)" = 1004 ] || echouer "La version 1004 n'est pas installée"
attendre "Captures est à jour"; sleep 0.6; screencapture -x "$sortie/maj-faite.png"
bouton; attendre "Nouveautés de la version 0.1.0 (1004)"; attendre "Second essai de nouveauté"
screencapture -x "$sortie/maj-nouveautes.png"; nommer "=Fermer"
sleep 6 # Le script de remplacement finit de surveiller la nouvelle version.
echo "Parcours : annonce, nouveautés, téléchargement et relance au clic, confirmation"

relancer 1006
attendre "Mise à jour disponible"; debut=$SECONDS
sleep 7; lit "Mise à jour disponible" || echouer "L'annonce est partie avant 10 secondes"
for _ in $(seq 20); do lit "Mise à jour disponible" || break; sleep 0.5; done
if lit "Mise à jour disponible"; then echouer "L'annonce est restée affichée"; fi
echo "Annonce : partie après $((SECONDS - debut)) secondes"
relancer 1006; sleep 5
if lit "Mise à jour disponible"; then echouer "La même version est annoncée deux fois"; fi
reglages; nommer "Mettre à jour…"; nommer "=Mettre à jour"
attendre "La mise à jour n'a pas abouti"; attendre "est abîmé"; screencapture -x "$sortie/maj-echec.png"
nommer "=Plus tard"; attendre "Mise à jour interrompue"
[ "$(numero)" = 1004 ] || echouer "Un fichier abîmé a été installé"
echo "Fichier abîmé : refusé et expliqué, une seule annonce par version"

relancer 1005
attendre "Mise à jour disponible"; bouton; nommer "=Mettre à jour"
attendre "Captures va se fermer" 60; nommer "=Relancer maintenant"
for _ in $(seq 100); do [ -e "$reel/refusee" ] && processus >/dev/null && break; sleep 0.5; done
[ "$(numero)" = 1004 ] || echouer "L'ancienne version n'est pas revenue"
attendre "La mise à jour n'a pas démarré"; bouton
attendre "La nouvelle version n'a pas démarré"; attendre "La version 0.1.0 (1004) a été remise en place"
screencapture -x "$sortie/maj-retablie.png"; nommer "=Fermer"; attendre "remise en place"
echo "Version qui ne démarre pas : l'ancienne revient, et l'app le dit"
