#!/bin/bash
# Essaie la visée et compare les images enregistrées à celles de macOS, prises avant le lancement de l'app.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
dossier="$(mktemp -d)/Captures"
sortie=build/rendu; mkdir -p "$sortie"
for outil in decor souris comparer; do
  [ -x "build/$outil" ] || swiftc "Tests/Rendu/$outil.swift" -o "build/$outil"
done
compter() { find "$dossier" -name '*.png' 2>/dev/null | wc -l | tr -d ' '; }
derniere() { ls -t "$dossier"/*.png | head -1; }
attendre() { for _ in $(seq 20); do [ "$(compter)" = "$1" ] && return; sleep 0.5; done; echo "Attendu : $1 image(s), trouvé : $(compter)" >&2; return 1; }

build/decor "$PWD/build/images/1.png" & decor=$!
sleep 2
screencapture -x "$sortie/reference-ecran.png"
screencapture -x -R400,340,320,240 "$sortie/reference-zone.png"
screencapture -x -o -l"$(build/souris fenetre $decor)" "$sortie/reference-fenetre.png"
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/capture-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT
sleep 3

build/souris bouton vide; sleep 1
build/souris zone 400 340 320 240 photo & geste=$!
sleep 1.4; screencapture -x "$sortie/visee.png"; wait $geste
attendre 1
build/comparer "$(derniere)" "$sortie/reference-zone.png"
echo "Zone : exacte"

build/souris raccourci; sleep 1; build/souris echap; sleep 1
[ "$(compter)" = 1 ]
echo "Échap : rien d'enregistré"

build/souris raccourci; sleep 1; build/souris ecran
attendre 2
cp "$(derniere)" "$sortie/capture-ecran.png"
build/comparer "$(derniere)" "$sortie/reference-ecran.png"
echo "Écran entier par le raccourci : exact, sans la capsule"

# Les options du bouton +, dans les trois dispositions. Fenêtre, puis Écran, donnent les mêmes images que macOS.
fermer_carte() { build/souris eloigner; build/souris nommer "$app" "Fermer" >/dev/null 2>&1 || true; sleep 1; }
options() { build/souris taille "$app" | grep -Eqx "$1"; }
attendues=("[0-9]+x104" 189x56 56x177); nombre=2; rang=0
for disposition in pastilles ligne colonne; do
  kill $app; wait $app 2>/dev/null || true
  build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -deploiement $disposition & app=$!
  sleep 2.5; build/souris eloigner; sleep 1.5
  taille=${attendues[$rang]}; rang=$((rang + 1))
  if options "$taille"; then echo "$disposition : options visibles au départ" >&2; exit 1; fi
  build/souris survoler-plus; screencapture -x "$sortie/options-$disposition.png"
  options "$taille" || { echo "$disposition : options absentes, attendu $taille, trouvé $(build/souris taille "$app" | tr '\n' ' ')" >&2; exit 1; }
  build/souris eloigner; sleep 1.2
  if options "$taille"; then echo "$disposition : les options ne se referment pas" >&2; exit 1; fi

  build/souris survoler-plus; build/souris nommer "$app" "Capturer : Fenêtre"; sleep 0.8; build/souris eloigner; sleep 0.5
  screencapture -x "$sortie/visee-fenetre-$disposition.png"
  build/souris ecran; nombre=$((nombre + 1)); attendre $nombre
  cp "$(derniere)" "$sortie/capture-fenetre.png"
  build/comparer "$(derniere)" "$sortie/reference-fenetre.png"
  fermer_carte

  build/souris survoler-plus; build/souris nommer "$app" "Capturer : Écran"
  nombre=$((nombre + 1)); attendre $nombre
  cp "$(derniere)" "$sortie/capture-ecran-$disposition.png"
  build/comparer "$(derniere)" "$sortie/reference-ecran.png"
  echo "$disposition : options ouvertes puis refermées, fenêtre et écran exacts"

  # Dans le coin opposé, tout est inversé : les options s'ouvrent vers la droite et vers le bas, sans sortir de l'écran.
  kill $app; wait $app 2>/dev/null || true
  build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin hautGauche -autorisationExpliquee YES -deploiement $disposition & app=$!
  sleep 2.5; build/souris eloigner; sleep 1.5
  build/souris survoler-plus hautGauche; screencapture -x "$sortie/options-$disposition-haut-gauche.png"
  options "$taille" || { echo "$disposition, en haut à gauche : options absentes" >&2; exit 1; }
  build/souris eloigner; sleep 1.2
  if options "$taille"; then echo "$disposition, en haut à gauche : les options ne se referment pas" >&2; exit 1; fi
  echo "$disposition : même chose en haut à gauche"
done

# Deux moniteurs, le second simulé à droite du premier : « Écran » demande lequel, et chacun donne la même image que macOS.
kill $app; wait $app 2>/dev/null || true
clang -fobjc-arc -framework Foundation -framework CoreGraphics Tests/Rendu/moniteur.m -o build/moniteur
build/moniteur 1 & moniteur=$!
trap 'screencapture -x "$sortie/capture-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor $moniteur 2>/dev/null || true' EXIT
sleep 4; build/souris eloigner; sleep 1
screencapture -x "$sortie/reference-ecran-1.png" "$sortie/reference-ecran-2.png"
principal=$(build/souris nom-ecran)
for disposition in pastilles ligne colonne; do
  build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -deploiement $disposition & app=$!
  sleep 2.5; build/souris eloigner; sleep 1.5
  build/souris survoler-plus; build/souris nommer "$app" "Capturer : Écran"; sleep 1.5
  screencapture -x "$sortie/choix-$disposition.png" "$sortie/choix-$disposition-2.png"
  [ "$(compter)" = "$nombre" ] || { echo "$disposition : capturé sans demander quel écran" >&2; exit 1; }

  # Échap, puis le départ du pointeur, referment le choix sans rien enregistrer.
  build/souris echap; sleep 0.8
  if build/souris nommer "$app" "Capturer : Moniteur simulé 1" >/dev/null; then echo "$disposition : Échap ne ferme pas le choix" >&2; exit 1; fi
  build/souris eloigner; sleep 1.5
  build/souris survoler-plus; build/souris nommer "$app" "Capturer : Écran"; sleep 1
  build/souris eloigner; sleep 1.5
  if build/souris nommer "$app" "Capturer : Moniteur simulé 1" >/dev/null; then echo "$disposition : le choix reste ouvert" >&2; exit 1; fi

  rang=0
  for nom in "$principal" "Moniteur simulé 1"; do
    rang=$((rang + 1))
    build/souris eloigner; sleep 1.5
    build/souris survoler-plus; build/souris nommer "$app" "Capturer : Écran"; sleep 1
    build/souris nommer "$app" "=Capturer : $nom"
    nombre=$((nombre + 1)); attendre $nombre
    cp "$(derniere)" "$sortie/capture-moniteur-$rang-$disposition.png"
    build/comparer "$(derniere)" "$sortie/reference-ecran-$rang.png"
    fermer_carte
  done
  echo "$disposition : chacun des deux moniteurs, exact"
  kill $app; wait $app 2>/dev/null || true
done
kill $moniteur; wait $moniteur 2>/dev/null || true

# Un bureau à quatre moniteurs : trois en rangée, dont le vrai à droite, et un en dessous. Chacun a sa taille, qui dit lequel a été capturé.
sleep 2
build/moniteur 3 & moniteur=$!
sleep 5; build/souris eloigner; sleep 1
screencapture -x "$sortie"/reference-quatre-{1,2,3,4}.png
largeur() { sips -g pixelWidth "$1" | awk '/pixelWidth/ {print $2}'; }
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -deploiement pastilles & app=$!
sleep 2.5
for choix in "$principal|$(largeur "$sortie/reference-ecran-1.png")" "Moniteur simulé 1|3440" "Moniteur simulé 2|2560" "Moniteur simulé 3|3008"; do
  nom=${choix%|*}; attendue=${choix#*|}
  build/souris eloigner; sleep 1.5
  build/souris survoler-plus; build/souris nommer "$app" "Capturer : Écran"; sleep 1.5
  screencapture -x "$sortie/choix-quatre.png"
  [ "$nom" != "Moniteur simulé 3" ] || build/souris taille "$app"
  build/souris nommer "$app" "=Capturer : $nom"
  nombre=$((nombre + 1)); attendre $nombre
  obtenue=$(largeur "$(derniere)")
  [ "$obtenue" = "$attendue" ] || { echo "$nom : largeur $obtenue, attendu $attendue" >&2; exit 1; }
  for reference in "$sortie"/reference-quatre-*.png; do
    if [ "$(largeur "$reference")" = "$attendue" ]; then build/comparer "$(derniere)" "$reference"; fi
  done
  fermer_carte
done
echo "Quatre moniteurs : chacun exact"
kill $moniteur; wait $moniteur 2>/dev/null || true
echo "App active : $(lsappinfo info -only name "$(lsappinfo front)")"

# Quitter pendant un enregistrement, ralenti pour l'essai : l'app attend que l'image soit écrite, puis se ferme.
kill $app; wait $app 2>/dev/null || true
avant=$(compter)
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -essaiEnregistrementLent 5 & app=$!
sleep 3
build/souris raccourci; sleep 1; build/souris ecran; sleep 1.5
build/souris quitter $app; sleep 1
[ "$(compter)" = "$avant" ] || { echo "Quitter : image écrite trop tôt, l'essai ne prouve rien" >&2; exit 1; }
kill -0 $app 2>/dev/null || { echo "Quitter : l'app s'est fermée sans attendre l'image" >&2; exit 1; }
for _ in $(seq 40); do kill -0 $app 2>/dev/null || break; sleep 0.5; done
if kill -0 $app 2>/dev/null; then echo "Quitter : l'app ne se ferme pas" >&2; exit 1; fi
wait $app
[ "$(compter)" = $((avant + 1)) ] || { echo "Quitter : capture perdue" >&2; exit 1; }
if pgrep -f "Captures.app/Contents/MacOS/Captures"; then echo "Quitter : un processus de l'app tourne encore" >&2; exit 1; fi
echo "Quitter pendant un enregistrement : image gardée, plus aucun processus"

# Accès à l'écran coupé, simulé : le point rouge seul, puis la carte au clic. L'accès rendu, l'app le confirme une fois.
domaine=io.github.rnj-t.captures
fenetres() { build/souris taille "$app" | tr '\n' ' '; }
carte_ouverte() { build/souris taille "$app" | grep -q '^340x'; }
echouer() { echo "Accès coupé : $1. Fenêtres : $(fenetres)" >&2; exit 1; }
avant=$(compter)
build/souris eloigner
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -autorisationAccordee YES -essaiSansAutorisation YES & app=$!
sleep 3; screencapture -x "$sortie/acces-coupe-repos.png"
if carte_ouverte; then echouer "la carte s'ouvre sans clic"; fi
build/souris bouton; sleep 1.2; screencapture -x "$sortie/acces-coupe-carte.png"
carte_ouverte || echouer "pas de carte après un clic sur +"
build/souris nommer "$app" "=Fermer"; sleep 1
if carte_ouverte; then echouer "« Fermer » ne ferme pas la carte"; fi
build/souris eloigner; build/souris raccourci; sleep 1.2
carte_ouverte || echouer "pas de carte après le raccourci"
build/souris nommer "$app" "=Rétablir l'accès"; sleep 1; screencapture -x "$sortie/acces-coupe-reglages.png"
carte_ouverte || echouer "la carte se ferme avant le retour de l'accès"
build/souris nommer "$app" "=Fermer"; sleep 1
[ "$(compter)" = "$avant" ] || echouer "une image a été enregistrée"
kill $app; wait $app 2>/dev/null || true
message() { build/souris taille "$app" | grep -E 'x56$' | grep -qvE '^(208|122|56)x'; }
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
vu=non; for _ in $(seq 30); do if message; then vu=oui; break; fi; sleep 0.1; done
screencapture -x "$sortie/acces-retabli.png"
[ "$vu" = oui ] || echouer "le retour de l'accès n'est pas confirmé"
if defaults read $domaine accesCoupe >/dev/null 2>&1; then echouer "la confirmation reviendrait au prochain lancement"; fi
echo "Accès coupé : rien sans clic, carte au clic et au raccourci, retour confirmé"
