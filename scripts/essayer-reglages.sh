#!/bin/bash
# Ouvre les réglages par le clic droit, les ferme avec ⌘W, change chaque choix et vérifie son effet.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
build/Captures.app/Contents/MacOS/Captures -dossier "$PWD/build/images" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/reglages-fin.png" || true; kill $app 2>/dev/null || true' EXIT
sleep 3
# La fenêtre mesure 460 points ; l'outil en retire 48, la marge d'ombre des panneaux.
ouverte() { build/souris taille "$app" | grep -q '^412x'; }

build/souris menu "$app" "$sortie/menu.png"; sleep 1.5
screencapture -x "$sortie/reglages.png"
ouverte || { echo "Réglages absents : $(build/souris taille "$app" | tr '\n' ' ')" >&2; exit 1; }
echo "Réglages : ouverts par le clic droit"
# Les cadres sont lus sans leur marge de 24 points de chaque côté.
hauteur=$(build/souris taille "$app" | sed -n 's/^412x//p' | head -1)
place=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); Math.round($.NSScreen.mainScreen.visibleFrame.size.height)')
[ $((hauteur + 48)) -le "$place" ] || { echo "Réglages plus hauts que l'écran : $((hauteur + 48)) points pour $place" >&2; exit 1; }
echo "Réglages : $((hauteur + 48)) points de haut, pour $place disponibles"
build/souris fermer; sleep 1
if ouverte; then echo "Les réglages sont restés ouverts" >&2; exit 1; fi
kill -0 $app
echo "Réglages : fermés avec ⌘W, l'app tourne toujours"

# Les choix, puis leur effet après un redémarrage.
domaine=io.github.rnj-t.captures
oublier() { for cle in raccourciTouche raccourciModificateurs raccourciNom copieAutomatique teinte apparence deploiement; do defaults delete $domaine $cle 2>/dev/null || true; done; }
trap 'screencapture -x "$sortie/reglages-fin.png" || true; kill $app 2>/dev/null || true; oublier' EXIT
echouer() { echo "$1" >&2; exit 1; }
garde() { local v; v=$(defaults read $domaine "$1" 2>/dev/null || echo absent); [ "$v" = "$2" ] || echouer "$1 : attendu $2, trouvé $v"; }
nommer() { build/souris nommer "$app" "$1"; sleep 0.6; }
build/souris eloigner; build/souris menu "$app" "$sortie/menu.png"; sleep 1.5; ouverte || echouer "Les réglages ne se rouvrent pas"

nommer "Modifier le raccourci"; build/souris k seul; sleep 0.4; screencapture -x "$sortie/reglages-refus.png"
garde raccourciNom absent; build/souris echap; sleep 0.4
nommer "Modifier le raccourci"; build/souris k; sleep 0.5
garde raccourciNom K; garde raccourciModificateurs 6144
echo "Raccourci : ⌘K refusé, Échap garde l'ancien, ⌃⌥K accepté"
nommer "Copier automatiquement"; garde copieAutomatique 1
for choix in "En ligne:ligne:189x56" "En colonne:colonne:56x177" "Pastilles:pastilles:[0-9]+x104" "En ligne:ligne:189x56"; do
  IFS=: read -r nom cle taille <<< "$choix"
  nommer "$nom"; garde deploiement "$cle"; sleep 0.6
  build/souris taille "$app" | grep -Eqx "$taille" || echouer "$nom : le bouton ne s'est pas développé ($(build/souris taille "$app" | tr '\n' ' '))"
  screencapture -x "$sortie/reglages-$cle.png"; sleep 3
  if build/souris taille "$app" | grep -Eqx "$taille"; then echouer "$nom : le bouton est resté développé"; fi
done
echo "Disposition du bouton + : choisie, montrée, puis refermée"
# Réglages ouverts, la capsule passe en haut à gauche : ses images doivent la suivre.
photo() { screencapture -x -l "$(build/souris fenetre "$app")" "$sortie/reglages-capsule-$1.png"; }
# Le menu a laissé la souris sur la capsule : elle s'en éloigne, sinon son retour ne réveille rien.
defaults delete $domaine coin 2>/dev/null || true
build/souris eloigner; sleep 1; photo droite; sleep 0.5; photo droite-bis
cmp -s "$sortie/reglages-capsule-droite.png" "$sortie/reglages-capsule-droite-bis.png" || echouer "Les réglages changent sans que la capsule bouge : comparaison impossible"
rm "$sortie/reglages-capsule-droite-bis.png"
# La machine perd parfois une partie du glisser simulé : il est retenté, deux fois au plus.
for essai in 1 2 3; do
  build/souris glisser "$sortie"; sleep 1.5; build/souris eloigner; sleep 1
  [ "$(defaults read $domaine coin 2>/dev/null || true)" != hautGauche ] || break
  echo "::warning::Glisser simulé incomplet, essai $essai"
done
screencapture -x "$sortie/reglages-ecran-gauche.png"
garde coin hautGauche; photo gauche
if cmp -s "$sortie/reglages-capsule-droite.png" "$sortie/reglages-capsule-gauche.png"; then echouer "Capsule à gauche : les images des réglages n'ont pas changé"; fi
echo "Capsule passée à gauche, réglages ouverts : leurs images ont changé"
nommer "Sombre"; garde apparence sombre
nommer "Violet"; garde teinte violet
sleep 0.5; screencapture -x "$sortie/reglages-choisis.png"
echo "Copie automatique, apparence et teinte : choix enregistrés"
nommer "Modifier le dossier"; sleep 1.5; screencapture -x "$sortie/reglages-dossier.png"
build/souris echap; sleep 1; garde dossier absent; ouverte || echouer "Annuler le dossier a fermé les réglages"
echo "Dossier : annuler garde l'emplacement"
build/souris fermer; sleep 0.5; kill $app; wait $app 2>/dev/null || true

dossier="$(mktemp -d)/Captures"
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
sleep 3; printf vide | pbcopy
build/souris k; sleep 1; screencapture -x "$sortie/reglages-visee.png"; build/souris zone 100 120 320 240
for _ in $(seq 10); do [ -d "$dossier" ] && break; sleep 0.5; done
# La machine perd parfois une partie du glisser simulé : la visée reste alors ouverte, et la zone est retracée.
if [ ! -d "$dossier" ] && build/souris etat "$app" | grep -q "Tracez une zone"; then
  echo "::warning::Glisser simulé incomplet, zone retracée"; build/souris zone 100 120 320 240
  for _ in $(seq 10); do [ -d "$dossier" ] && break; sleep 0.5; done
fi
sleep 1.5
screencapture -x "$sortie/reglages-carte.png"
[ "$(find "$dossier" -name '*.png' | wc -l | tr -d ' ')" = 1 ] || { build/souris etat "$app"; build/souris taille "$app"; tail -5 "$HOME/Library/Logs/Captures.log" || true; false; } || echouer "⌃⌥K n'a rien capturé après le redémarrage"
osascript -e 'clipboard info' | grep -q PNGf || echouer "Copie automatique : presse-papiers sans image"
build/souris raccourci; sleep 0.7; build/souris zone 100 120 320 240; sleep 2
[ "$(find "$dossier" -name '*.png' | wc -l | tr -d ' ')" = 1 ] || echouer "L'ancien raccourci capture encore"
garde deploiement ligne
echo "Après un redémarrage : ⌃⌥K capture et copie, ⇧⌘2 ne fait plus rien"
