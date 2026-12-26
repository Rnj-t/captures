#!/bin/bash
# Compte les autorisations de toutes les apps avant et après la remise à zéro de celles de Captures.
cd "$(dirname "$0")/.."; mkdir -p build/rendu
swiftc Tests/Rendu/souris.swift -o build/souris
id=io.github.rnj-t.captures; installee=/Applications/Captures.app
bases() { for b in "/Library/Application Support/com.apple.TCC/TCC.db" "$HOME/Library/Application Support/com.apple.TCC/TCC.db"; do
  echo "  $b : $(sudo sqlite3 "$b" 'select count(*) from access') lignes"; sudo sqlite3 "$b" "select service,client,auth_value from access" | sort > "/tmp/tcc-$1-$(echo "$b" | cksum | cut -d' ' -f1)"; done; }
essai() { build/souris nommer "$1" "Rien" | tail -1 | cut -c1-300; }
d="$(mktemp -d)/Captures"; mkdir "$d"; build/souris eloigner
echo "== tccutil seul, app en marche"; ditto build/Captures.app "$installee"
"$installee/Contents/MacOS/Captures" -dossier "$d" -coin basDroite -autorisationExpliquee YES & app=$!; sleep 4
bases a; essai $app; tccutil reset All $id; sleep 1; bases b; essai $app
for f in /tmp/tcc-a-*; do diff "$f" "${f/-a-/-b-}" | head -40; done
echo "== app effacée"; rm -rf "$installee"; sleep 1; essai $app; build/souris taille $app
echo "== clic après effacement"; build/souris clic; sleep 1.5; build/souris taille $app; kill -0 $app && echo "tourne"; sample $app 1 2>/dev/null | sed -n 1,40p; kill $app
