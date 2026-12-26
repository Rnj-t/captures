# Décisions de conception

Les identifiants `CAP-…` renvoient aux tickets du projet Linear « Captures ».

## Décidé

Décisions prises le 25 décembre 2026.

| Sujet | Décision | Ticket |
|---|---|---|
| Plateforme | Mac uniquement, macOS 26 minimum | CAP-1 |
| Technologie | Swift natif | CAP-1 |
| Style | Propre à l'app, en Liquid Glass | CAP-1, CAP-19 |
| Capture | L'app capture elle-même l'écran, en PNG, sans la capsule ni le pointeur | CAP-4 |
| Raccourci | `⇧⌘2`, modifiable dans les réglages. Il faut ⌘ ou ⌃, mais pas ⌘ seul : `⌘C` cesserait de marcher dans les autres apps | CAP-4, CAP-17 |
| Autorisation d'écran | Expliquée au premier lancement, puis au clic sur le bouton de capture | CAP-5 |
| Dossier | Choisi au premier lancement. Une app déjà utilisée garde Images/Captures, sans question | CAP-13 |
| Disque débranché | Les captures vont dans « Captures en attente », dans Images, et rejoignent le disque à son retour. L’app le dit au débranchement | CAP-13 |
| Changer de dossier | L’app propose de déplacer les captures ou de les laisser en place. Aucun fichier n’est remplacé | CAP-17 |
| Copie automatique | Réglable, désactivée au départ, jamais pour AirDrop | CAP-12 |
| AirDrop | Les images reçues de l'iPhone rejoignent les captures, une fois la réception activée, au premier lancement ou dans les réglages | CAP-15, CAP-16 |
| AirDrop, images concernées | Seulement celles reçues après l'activation. Une image remise dans Téléchargements n'est pas reprise | CAP-16 |
| AirDrop, date | Une photo se range à sa date d'arrivée, et non à celle de la prise de vue | CAP-16 |
| AirDrop, plateau ou aperçu ouvert | Un message avec « Annuler » remplace la carte | CAP-16 |
| Photos HEIC | Original conservé, copie en JPEG | CAP-16 |
| Apparence | Auto (suit le Mac), Clair ou Sombre | CAP-18 |
| Teinte du verre | Aucune au départ ; six couleurs au choix, à intensité limitée | CAP-26 |
| Capsule sans capture | Un rond avec le picto au centre, sans nombre ni flèche | CAP-27 |
| Capsule au repos | Réduite dès que le pointeur la quitte, ou après 4 secondes sans activité ; reprend sa taille à l’approche du pointeur. Dans les deux sens, elle reste ancrée à son coin | CAP-28 |
| Icône de l’app | Une image cadrée par le viseur, en bleu macOS, avec une version sombre | CAP-29 |
| Fermer la carte d’arrivée | Croix ou Échap ; l’image est gardée. Même règle pour AirDrop | CAP-7, CAP-16 |
| Départ de la carte d’arrivée | Seule après 6 secondes ; retenue sous le pointeur, puis 3 secondes après son départ | CAP-7 |
| Fermetures | Toujours animées, plus rapides que les ouvertures | CAP-19 |
| Suppression | Vers la corbeille du Mac | CAP-8 |
| Plateau | Un clic sur la capsule l’ouvre et le ferme. Deux colonnes par jour ; changer de filtre décoche ce qui n’est plus visible | CAP-8 |
| Aperçu | Un clic sur une vignette, ou sur la carte d’arrivée, ouvre la capture en grand, jamais au-delà de sa taille réelle. Les flèches suivent l’ordre du plateau et reviennent au début ; Échap ou un clic à côté ferme. « Copier le texte » n’apparaît que si l’image en contient | CAP-10 |
| Recherche | Dans le nom et le texte des captures, sans accents ni majuscules. Une capture convient si elle contient tous les mots, dans n’importe quel ordre | CAP-11 |
| Lecture du texte | Sur le Mac, une fois par image, seulement quand le plateau ou l’aperçu est ouvert. Le plateau indique combien d’images restent à lire | CAP-11 |
| Clavier et plateau | Le plateau ne prend le clavier qu’au clic dans le champ de recherche. Échap efface la recherche, puis ferme le plateau | CAP-11 |
| Copier plusieurs captures | Comme fichiers ; une seule est copiée comme image | CAP-8, CAP-9 |
| Réglages | Une fenêtre macOS à part, sans verre, ouverte par un clic droit sur la capsule, et non dans le plateau. Le menu se limite à « Réglages » et « Quitter Captures » | CAP-17, CAP-24 |
| Mise à jour | Discrète, en bas de la fenêtre des réglages. L’état, comme « à jour », ne se clique pas ; le bouton dit toujours ce qu’il fait | CAP-17, CAP-25 |
| Quitter | Clic droit sur la capsule, ou depuis les réglages | CAP-24 |
| Glisser une sélection | Glisser une capture cochée emporte toute la sélection ; une capture non cochée part seule. Échap annule le glisser et garde la sélection | CAP-9 |
| Désinstallation | Complète, vérifiée élément par élément | CAP-21, CAP-22 |
| Captures à la désinstallation | Seules celles que l’app a enregistrées, reconnues à leur nom, vont à la corbeille. Une image ajoutée ou renommée à la main reste en place | CAP-21 |
| Désinstallation, disque débranché | L’app prévient que les captures du disque y resteront, et demande s’il faut garder ou supprimer celles qui attendent dans Images | CAP-21 |
| Désinstallation incomplète | Un élément qui n’a pas pu être supprimé est marqué d’une croix ; si c’est l’application, l’app demande de la mettre soi-même à la corbeille | CAP-21 |
| Désinstalleur séparé | Fourni dans l’image disque. Il nettoie ce qui reste quand l’app a été jetée directement à la corbeille, sans rien installer | CAP-22 |
| Désinstalleur séparé, app encore installée | Il ne supprime rien et renvoie vers les réglages de l’app | CAP-22 |
| Repère rouge d’autorisation | Reste visible sur la capsule réduite, puis passe sur le bouton de capture au réveil | CAP-28 |
| Signature | Locale, sans compte Apple Developer payant | CAP-20 |
| Fenêtre d’installation | Celle du Finder, avec un fond dessiné : une seule taille d’icône, sans verre. Elle explique comment autoriser la première ouverture | CAP-20 |

## À vérifier sur un vrai Mac

Ces points peuvent changer la conception. Ils passent en premier.

1. **Le verre reste-t-il net quand l'app n'a pas le focus ?** Oui, validé sur un MacBook sous macOS 27.3 le 25 décembre 2026 (CAP-1).
2. **Une image reçue par AirDrop est-elle reconnaissable ?** Oui, vérifié le 26 décembre 2026, en HEIC et en PNG : `com.apple.quarantine` cite `sharingd`. Quatre images envoyées ensemble portent la même heure, à la seconde près. L'expéditeur n'y figure pas (CAP-2).
3. **Combien de mémoire l'app utilise-t-elle ?** Les seuils seront fixés à partir des mesures (CAP-23).
4. **À quelle fréquence macOS redemande-t-il l'autorisation d'écran ?** Depuis macOS 15, ce peut être [chaque mois](https://tidbits.com/2024/08/19/apple-reduces-excessive-sequoia-permission-requests-shifts-to-monthly/) (CAP-5).

## Limites connues

- Avec une signature locale, l'app s'ouvre sur le Mac où elle est construite. Ailleurs, macOS bloque la première ouverture.
- macOS ne permet pas à une app de recevoir AirDrop directement : elle surveille le dossier Téléchargements.
- Les journaux de macOS et les sauvegardes Time Machine échappent à la désinstallation.
