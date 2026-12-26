#!/bin/bash
# Mesure la mémoire avant, pendant et après l'aperçu d'une grande capture, avec et sans lecture du texte.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
[ -x build/texte ] || swiftc Tests/Rendu/texte.swift -o build/texte
echouer() { echo "$1" >&2; exit 1; }
memoire() { footprint "$app" 2>/dev/null | sed -nE 's/.*[Ff]ootprint: ([0-9]+) MB.*/\1/p' | head -1; }
# Détail des plus gros types de mémoire. Les images décodées sont dans « CG image », les textures dans « IOSurface ».
detail() { echo "  $1 : $(memoire) Mo"; footprint "$app" 2>/dev/null | grep -E '^ *[0-9.]+ (KB|MB) ' | sort -k2,2r -k1,1nr | sed -n 1,5p | sed 's/^/     /'; }
apercu() { build/souris apercu "$app"; }
ouvrir() { build/souris plateau "$app" ouvrir; for _ in $(seq 20); do sleep 0.3; apercu && return; done; echouer "L'aperçu ne s'est pas ouvert"; }
fermer() { build/souris echap; sleep 1; ! apercu || echouer "L'aperçu ne s'est pas fermé"; }
index="$HOME/Library/Application Support/Captures/textes.json"
app=; trap '[ -z "$app" ] || kill $app 2>/dev/null || true' EXIT

dossier="$(mktemp -d)/Captures"; mkdir "$dossier"
build/texte "$dossier/petite.png" "Bonjour Captures"
sips -s format png -z 3840 5120 "$dossier/petite.png" --out "$dossier/grande.png" >/dev/null; rm "$dossier/petite.png"

mesurer() { # nom, options de l'app
  local nom=$1; shift
  rm -f "$index"
  build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES "$@" & app=$!; sleep 4
  echo "== $nom"
  detail "Au repos"
  build/souris clic; sleep 3; echo "  Lecteur de texte : $(footprint "$(pgrep -f "Captures --lire-texte" | head -1)" 2>/dev/null | sed -nE "s/.*[Ff]ootprint: ([0-9]+) MB.*/\1/p" | head -1) Mo"; sleep 9; detail "Plateau ouvert, images lues"
  ouvrir; sleep 3; detail "Aperçu ouvert"
  fermer; sleep 5; detail "Aperçu fermé"
  local suite="" premiere; premiere=$(memoire)
  for tour in $(seq 10); do ouvrir; sleep 0.5; fermer; [ $((tour % 5)) -ne 0 ] || suite="$suite $(memoire)"; done
  echo "  Après 5 et 10 autres ouvertures :$suite Mo"
  local reste; reste=$(memoire); sleep 3
  echo "  Panneaux et images encore présents : $(heap "$app" 2>/dev/null | { grep -E 'CGImage |PanneauVerre|VueHote|Captures\.Apercu' || true; } | sed -n 1,8p | tr -s ' ' | tr '
' ';')"
  if pgrep -f 'Captures --lire-texte' >/dev/null; then echouer "Le lecteur de texte tourne encore"; fi
  build/souris clic; sleep 3; detail "Plateau fermé"
  kill $app; wait $app 2>/dev/null || true; app=
  # Une capture montrée en grand occupe environ 5 Mo : au-delà, l'app en garde plusieurs.
  [ $((reste - premiere)) -le 10 ] || echouer "La mémoire augmente à chaque ouverture : $premiere puis $reste Mo"
  [ "$reste" -le 60 ] || echouer "L'app garde $reste Mo après l'aperçu"
}
mesurer "Sans lecture du texte" -essaiSansTexte YES
mesurer "Avec lecture du texte"
