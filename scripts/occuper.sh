#!/bin/bash
# Garde le disque de l'image ouvert 20 secondes après le démontage de son volume, comme macOS le fait parfois.
v="/Volumes/Installer Captures"
until [ -d "$v" ]; do sleep 0.1; done
d=$(df "$v" | awk 'END{print $1}' | sed -E 's/s[0-9]+$//')
exec 3<"$d" || exec 3<"${d/disk/rdisk}"
echo "occupé : $d"
while [ -d "$v" ]; do sleep 0.1; done
sleep 20; echo "libéré : $d"
