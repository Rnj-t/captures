# Décisions de conception

Les identifiants `MAC-…` renvoient aux tickets du projet Linear « Captures ». Les branches et commits plus anciens les citent en `CAP-…`, avec les mêmes numéros.

## Décidé

Décisions prises le 25 décembre 2026.

| Sujet | Décision | Ticket |
|---|---|---|
| Plateforme | Mac uniquement, macOS 26 minimum | MAC-1 |
| Technologie | Swift natif | MAC-1 |
| Style | Propre à l'app, en Liquid Glass | MAC-1, MAC-19 |
| Capture | L'app capture elle-même l'écran, en PNG, sans la capsule ni le pointeur | MAC-4 |
| Types de capture | Au survol, le bouton + se développe et montre Écran et Fenêtre, puis se referme ; les options ne restent jamais affichées. Un clic sur + ou le raccourci lance la zone, où un simple clic prend tout l’écran. Décidé le 26 décembre 2026 | MAC-80 |
| Capture d’un écran | Avec un seul moniteur, immédiate. Avec plusieurs, « Quel écran ? » remplace les options : une rangée de miniatures de même hauteur, de gauche à droite, avec leur nom ; le vrai moniteur est encadré au survol. Prévu pour quatre moniteurs. Un clic capture. Ce choix se referme au départ du pointeur ou avec Échap. Écartés : désigner l’écran lui-même, une pastille par écran, un plan qui reproduit la position des moniteurs. Décidé le 26 décembre 2026 | MAC-80, MAC-84 |
| Capture d’une fenêtre | Un clic sur la fenêtre éclairée. Elle sort seule et entière, même recouverte en partie, sans son ombre. Un clic à côté des fenêtres ne fait rien | MAC-80 |
| Disposition du bouton + | Trois choix illustrés dans les réglages : Pastilles (au départ), En ligne ou En colonne. Le vrai bouton se développe un instant pour montrer le choix | MAC-80 |
| Bouton + et plateau ouvert | Le survol n’ouvre pas les options, pour garder la sélection | MAC-80 |
| Capsule à gauche de l’écran | Tout est en miroir : la capsule reste contre le bord, le bouton + passe à sa droite et tout s’ouvre vers le centre. Dans les réglages, les images du bouton + montrent la capsule du même côté. Écartés : le + contre le bord, la capsule debout. Validé le 26 décembre 2026 | MAC-80, MAC-83 |
| Raccourci | `⇧⌘2`, modifiable dans les réglages. Il faut ⌘ ou ⌃, mais pas ⌘ seul : `⌘C` cesserait de marcher dans les autres apps | MAC-4, MAC-17 |
| Autorisation d'écran | Expliquée au premier lancement, puis au clic sur le bouton de capture | MAC-5 |
| Accès à l’écran coupé | Seul le point rouge prévient. La carte qui propose de rétablir l’accès s’ouvre au clic sur + ou avec le raccourci, jamais d’elle-même. Un court message confirme le retour de l’accès. Décidé le 26 décembre 2026 | MAC-6 |
| Dossier | Choisi au premier lancement. Une app déjà utilisée garde Images/Captures, sans question | MAC-13 |
| Disque débranché | Les captures vont dans « Captures en attente », dans Images, et rejoignent le disque à son retour. L’app le dit au débranchement. Une copie interrompue reprend sans perte ni doublon | MAC-13, MAC-14 |
| Changer de dossier | L’app propose de déplacer les captures ou de les laisser en place. Aucun fichier n’est remplacé | MAC-17 |
| Copie automatique | Réglable, désactivée au départ, jamais pour AirDrop | MAC-12 |
| AirDrop | Les images reçues de l'iPhone rejoignent les captures, une fois la réception activée, au premier lancement ou dans les réglages | MAC-15, MAC-16 |
| AirDrop, images concernées | Seulement celles reçues après l'activation. Une image remise dans Téléchargements n'est pas reprise | MAC-16 |
| AirDrop, date | Une photo se range à sa date d'arrivée, et non à celle de la prise de vue | MAC-16 |
| AirDrop, repère | L’icône d’AirDrop fournie par macOS, sans cercle autour, en haut à gauche de chaque image reçue dans le plateau, et devant la date dans l’aperçu | MAC-16 |
| AirDrop, plateau ou aperçu ouvert | Un message avec « Annuler » remplace la carte | MAC-16 |
| Photos HEIC | Original conservé, copie en JPEG | MAC-16 |
| Apparence | Auto (suit le Mac), Clair ou Sombre | MAC-18 |
| Teinte du verre | Aucune au départ ; six couleurs au choix, à intensité limitée | MAC-26 |
| Capsule sans capture | Un rond avec le picto au centre, sans nombre ni flèche | MAC-27 |
| Capsule au repos | Réduite dès que le pointeur la quitte, ou après 4 secondes sans activité ; reprend sa taille à l’approche du pointeur. Dans les deux sens, elle reste ancrée à son coin | MAC-28 |
| Icône de l’app | Une image cadrée par le viseur, en bleu macOS, avec une version sombre | MAC-29 |
| Fermer la carte d’arrivée | Croix ou Échap ; l’image est gardée. Même règle pour AirDrop | MAC-7, MAC-16 |
| Départ de la carte d’arrivée | Seule après 6 secondes ; retenue sous le pointeur, puis 3 secondes après son départ | MAC-7 |
| Fermetures | Toujours animées, plus rapides que les ouvertures | MAC-19 |
| Suppression | Vers la corbeille du Mac | MAC-8 |
| Plateau | Un clic sur la capsule l’ouvre et le ferme. Deux colonnes par jour ; changer de filtre décoche ce qui n’est plus visible | MAC-8 |
| Aperçu | Un clic sur une vignette, ou sur la carte d’arrivée, ouvre la capture en grand, jamais au-delà de sa taille réelle. Les flèches suivent l’ordre du plateau et reviennent au début ; Échap ou un clic à côté ferme. « Copier le texte » n’apparaît que si l’image en contient | MAC-10 |
| Recherche | Dans le nom et le texte des captures, sans accents ni majuscules. Une capture convient si elle contient tous les mots, dans n’importe quel ordre | MAC-11 |
| Lecture du texte | Sur le Mac, une fois par image, seulement quand le plateau ou l’aperçu est ouvert. Le plateau indique combien d’images restent à lire | MAC-11 |
| Clavier et plateau | Le plateau ne prend le clavier qu’au clic dans le champ de recherche. Échap efface la recherche, puis ferme le plateau | MAC-11 |
| Copier plusieurs captures | Comme fichiers ; une seule est copiée comme image | MAC-8, MAC-9 |
| Réglages | Une fenêtre macOS à part, sans verre, ouverte par un clic droit sur la capsule, et non dans le plateau. Le menu se limite à « Réglages » et « Quitter Captures » | MAC-17, MAC-24 |
| Réglages sur un petit écran | La fenêtre reste entre la barre des menus et le Dock ; son contenu défile. « Désinstaller » et « Quitter » restent visibles | MAC-80 |
| Mise à jour | Rien ne se télécharge ni ne se relance sans un clic. Le parcours montre les nouveautés, les étapes, propose la relance, puis confirme. Il s’ouvre par un bouton dans les réglages, dont le nom dit toujours ce qu’il fait | MAC-17, MAC-25 |
| Annonce d’une mise à jour | Une seule fois par version, près de la capsule, pendant 10 secondes ; retenue sous le pointeur, puis 3 secondes après son départ. Ensuite, un point bleu reste sur le bouton des réglages | MAC-25 |
| Mise à jour en échec | L’app dit ce qui a échoué et propose de réessayer. Si la nouvelle version ne démarre pas, l’ancienne revient et l’app le dit | MAC-25 |
| Quitter | Clic droit sur la capsule, ou depuis les réglages. Une capture en cours d’enregistrement est terminée avant la fermeture | MAC-24 |
| Légèreté | Seuils, vérifiés par 100 captures sur une machine de GitHub : 30 Mo au repos, 50 Mo après 100 captures, 75 Mo plateau ouvert ; au repos, 0,1 % d’un cœur et 1 réveil par seconde ; 1 % d’un cœur quand le pointeur reste sur la capsule ; entre la fin du tracé et la carte, 200 ms en valeur médiane et 1 seconde au plus. Décidé le 27 décembre 2026, à confirmer par une mesure sur un vrai Mac | MAC-23 |
| Glisser une sélection | Glisser une capture cochée emporte toute la sélection ; une capture non cochée part seule. Échap annule le glisser et garde la sélection | MAC-9 |
| Désinstallation | Complète, vérifiée élément par élément | MAC-21, MAC-22 |
| Captures à la désinstallation | Seules celles que l’app a enregistrées, reconnues à leur nom, vont à la corbeille. Une image ajoutée ou renommée à la main reste en place | MAC-21 |
| Désinstallation, disque débranché | L’app prévient que les captures du disque y resteront, et demande s’il faut garder ou supprimer celles qui attendent dans Images | MAC-21 |
| Désinstallation incomplète | Un élément qui n’a pas pu être supprimé est marqué d’une croix ; si c’est l’application, l’app demande de la mettre soi-même à la corbeille | MAC-21 |
| Désinstalleur séparé | Fourni dans l’image disque. Il nettoie ce qui reste quand l’app a été jetée directement à la corbeille, sans rien installer | MAC-22 |
| Désinstalleur séparé, app encore installée | Il ne supprime rien et renvoie vers les réglages de l’app | MAC-22 |
| Capsule, ouverture | L’inverse exact de la fermeture, même durée (0,42 s) : le bouton de capture sort de la capsule comme une goutte | MAC-19 |
| Repère rouge d’autorisation | Reste visible sur la capsule réduite, puis passe sur le bouton de capture au réveil | MAC-28 |
| Signature | Locale, sans compte Apple Developer payant | MAC-20 |
| Fenêtre d’installation | Celle du Finder, avec un fond dessiné : une seule taille d’icône, sans verre. Elle explique comment autoriser la première ouverture | MAC-20 |

## À vérifier sur un vrai Mac

Ces points peuvent changer la conception. Ils passent en premier.

1. **Le verre reste-t-il net quand l'app n'a pas le focus ?** Oui, validé sur un MacBook sous macOS 27.3 le 25 décembre 2026 (MAC-1).
2. **Une image reçue par AirDrop est-elle reconnaissable ?** Oui, vérifié le 26 décembre 2026, en HEIC et en PNG : `com.apple.quarantine` cite `sharingd`. Quatre images envoyées ensemble portent la même heure, à la seconde près. L'expéditeur n'y figure pas (MAC-2).
3. **Combien de mémoire l'app utilise-t-elle sur un vrai Mac ?** Les seuils viennent d'une machine de GitHub, au petit écran non Retina (MAC-23).
4. **À quelle fréquence macOS redemande-t-il l'autorisation d'écran ?** Depuis macOS 15, ce peut être [chaque mois](https://tidbits.com/2024/08/19/apple-reduces-excessive-sequoia-permission-requests-shifts-to-monthly/) (MAC-5).

## Limites connues

- Avec une signature locale, l'app s'ouvre sur le Mac où elle est construite. Ailleurs, macOS bloque la première ouverture.
- macOS ne permet pas à une app de recevoir AirDrop directement : elle surveille le dossier Téléchargements.
- Les journaux de macOS et les sauvegardes Time Machine échappent à la désinstallation.
