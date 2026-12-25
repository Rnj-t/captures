# Décisions de conception

Les identifiants `OTOP-…` renvoient aux tickets du projet Linear « Captures ».

## Décidé

Décisions prises le 25 décembre 2026.

| Sujet | Décision | Ticket |
|---|---|---|
| Plateforme | Mac uniquement, macOS 26 minimum | OTOP-159 |
| Technologie | Swift natif | OTOP-159 |
| Style | Propre à l'app, en Liquid Glass | OTOP-159, OTOP-177 |
| Capture | L'app capture elle-même l'écran | OTOP-162 |
| Raccourci | `⇧⌘2`, modifiable dans les réglages | OTOP-162, OTOP-175 |
| Dossier | Choisi au premier lancement | OTOP-171 |
| Copie automatique | Réglable, désactivée au départ, jamais pour AirDrop | OTOP-170 |
| AirDrop | Les images reçues de l'iPhone rejoignent les captures | OTOP-173, OTOP-174 |
| Photos HEIC | Original conservé, copie en JPEG | OTOP-174 |
| Apparence | Auto (suit le Mac), Clair ou Sombre | OTOP-176 |
| Suppression | Vers la corbeille du Mac | OTOP-166 |
| Quitter | Clic droit sur la capsule, ou depuis les réglages | OTOP-182 |
| Désinstallation | Complète, vérifiée élément par élément | OTOP-179, OTOP-180 |
| Signature | Locale, sans compte Apple Developer payant | OTOP-178 |

## À vérifier sur un vrai Mac

Ces points peuvent changer la conception. Ils passent en premier.

1. **Le verre reste-t-il net quand l'app n'a pas le focus ?** Des développeurs [signalent un simple flou](https://www.hackingwithswift.com/forums/swiftui/glasseffect-in-floating-window-panel/30067) dans un panneau flottant (OTOP-159).
2. **Une image reçue par AirDrop est-elle reconnaissable ?** L'app compte sur la marque laissée sur le fichier ; les sources trouvées datent surtout de 2020 (OTOP-160).
3. **Combien de mémoire l'app utilise-t-elle ?** Les seuils seront fixés à partir des mesures (OTOP-181).
4. **À quelle fréquence macOS redemande-t-il l'autorisation d'écran ?** Depuis macOS 15, ce peut être [chaque mois](https://tidbits.com/2024/08/19/apple-reduces-excessive-sequoia-permission-requests-shifts-to-monthly/) (OTOP-163).

## Limites connues

- Avec une signature locale, l'app s'ouvre sur le Mac où elle est construite. Ailleurs, macOS bloque la première ouverture.
- macOS ne permet pas à une app de recevoir AirDrop directement : elle surveille le dossier Téléchargements.
- Les journaux de macOS et les sauvegardes Time Machine échappent à la désinstallation.
