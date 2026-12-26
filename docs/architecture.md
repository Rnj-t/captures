# Architecture

Le choix de Swift natif est validé. Le reste de cette page est une proposition, à confirmer par le code.

## Briques d'Apple

| Besoin | Outil |
|---|---|
| Interface | SwiftUI |
| Panneau flottant qui ne prend pas le focus | AppKit, `NSPanel` non activant |
| Verre et fusion des formes | `glassEffect`, `GlassEffectContainer`, `glassEffectID` |
| Capture | ScreenCaptureKit |
| Texte dans les images | Vision |
| Raccourci global | `RegisterEventHotKey` |
| Ouverture à la connexion | `SMAppService` |
| Échap, pour fermer la carte ou annuler une sélection | `RegisterEventHotKey`, seulement pendant ce temps |
| Suppression | `FileManager.trashItem` |

Aucune dépendance externe n'est prévue.

## Règles de légèreté

- Réagir aux événements, sans minuteur permanent.
- Ne garder en mémoire que les vignettes ; lire l'original à l'ouverture.
- Dans le plateau, ne créer que les vignettes proches de l'écran, et borner leur mémoire à 40 Mo. macOS relit l'image d'origine pour fabriquer chaque vignette, sans la garder.
- Dans l'aperçu, ne garder qu'une image à la fois, réduite à la taille de l'écran, et la libérer à la fermeture.
- Lire le texte et réduire les images de l'aperçu dans un processus à part, le même programme lancé avec `--lecteur`. Après usage, macOS garde environ 90 Mo pour le texte, et jusqu'à 170 Mo d'images réduites : ce processus s'arrête après 5 secondes sans demande, et macOS reprend tout.
- À la fermeture d'un panneau, vider son contenu : macOS peut garder le panneau, mais pas les images.
- Lire le texte d'une image une seule fois, et seulement quand le plateau ou l'aperçu est ouvert. Il est gardé dans un index, à relire seulement si l'image change.
- Réserver le verre à la capsule, au plateau et aux cartes, sans l'appliquer à chaque vignette.

## Verre

- Utiliser le verre standard d'Apple, `.regular`, sans opacité ajoutée. La teinte choisie dans les réglages s'y ajoute avec `tint`, à dose limitée. Il s'adapte au fond pour garder le texte lisible. Apple réserve `.clear` aux éléments posés sur des photos ou des vidéos ([recommandations](https://developer.apple.com/design/human-interface-guidelines/materials)).
- Le panneau n'est jamais la fenêtre active : `PanneauVerre` répond « active » à la place d'AppKit, par une méthode privée. Sans cela, macOS remplace le verre par un flou.
- L'icône `Ressources/Icone.icon` est en couches : macOS y ajoute le verre et choisit la version claire ou sombre.
- Juger l'aspect sur un vrai Mac. Une machine virtuelle ne sert qu'à contrôler la compilation, les gestes, le focus et la mémoire.

## Données

- Les captures sont des images ordinaires, dans le dossier choisi. Elles restent lisibles sans l'app.
- L'index et les vignettes peuvent être reconstruits à partir des images.
- Tout fichier créé par l'app hors de ce dossier doit être ajouté à la désinstallation dans la même modification.

- L'épingle est une marque posée sur l'image elle-même (attribut étendu `io.github.rnj-t.captures.epinglee`). Elle suit l'image renommée ou déplacée, sans index à tenir à jour. Certains services de synchronisation peuvent la perdre.

- Une image reçue par AirDrop est reconnue à la marque de macOS (`com.apple.quarantine`, qui cite `sharingd`). L'app surveille Téléchargements par événements, attend une seconde sans changement, puis déplace l'envoi. Elle regarde encore pendant 5 secondes après un événement, car la marque peut être posée après la création du fichier. Elle pose sur chaque image `io.github.rnj-t.captures.recue`, avec l'heure d'arrivée : le plateau s'en sert comme date.

- Une image change de disque par copie : sous un nom caché (`.captures-copie-…`), puis sous son vrai nom. L'original n'est supprimé qu'une fois la copie complète et écrite sur le disque. Une copie interrompue est retirée au déplacement suivant.

Fichiers créés hors du dossier des captures, à supprimer à la désinstallation :

- `~/Library/Preferences/io.github.rnj-t.captures.plist` : les réglages ;
- `~/Library/Application Support/Captures` : les mises à jour téléchargées et `textes.json`, le texte lu dans les images. Lui seul contient des données privées : il n'est lisible que par l'utilisateur, n'est pas sauvegardé et oublie les images supprimées à la prochaine ouverture du plateau ;
- `~/Library/Logs/Captures.log` : le journal ;
- `Captures-copie`, dans le dossier temporaire : les photos HEIC copiées en JPEG avec d'autres images. Remplacé à la copie suivante ;
- `Captures en attente`, dans Images : des captures, seulement si un disque externe est débranché. À traiter comme les autres captures, selon le choix de les garder ou non.

La liste est tenue dans `Desinstallation.Traces`, avec les dossiers que macOS peut créer au nom de l'app (caches et état des fenêtres). `Captures-signature` n'y est pas.

Ordre de la désinstallation : captures, ouverture à la connexion (`SMAppService.mainApp.unregister()`), autorisations (`tccutil reset All`), fichiers, puis l'app elle-même. Un court script attend la fermeture de l'app pour retirer ce que macOS aurait réécrit entre-temps.

Le désinstalleur séparé est le même programme, dans une app à part qui porte la clé `DesinstalleurSepare`. Il garde l'identifiant de Captures : `tccutil` refuse un identifiant que macOS ne connaît plus. Si l'app est encore installée, il renvoie vers ses réglages.

## Livraison

La méthode vient de [Presse-papiers](https://github.com/Rnj-t/presse-papiers-macos).

1. Chaque envoi sur une branche est testé, construit et essayé sur une machine macOS de GitHub.
2. Chaque envoi sur `main` publie en plus une version numérotée, comme `v0.1.0-57`, avec `Captures.dmg` pour installer et `Captures.zip` pour les mises à jour.
3. L'app installée cherche une nouvelle version environ toutes les six heures. macOS choisit le moment, sans minuteur dans l'app.
4. Elle la propose avec ses nouveautés, lues dans la note de version. Au clic, elle télécharge le fichier, puis vérifie son empreinte et sa signature.
5. À un second clic, elle se ferme, est remplacée, puis se relance et confirme. Si la nouvelle version ne démarre pas, l'ancienne est remise en place et l'app le dit.

Les nouveautés s'écrivent dans `docs/nouveautes.md` avant chaque publication. Un changement de ce seul fichier ne publie rien.

Pour publier, il faut une seule fois lancer `scripts/creer-certificat.sh` sur un Mac, puis coller le résultat dans le secret `CERTIFICAT` de l'environnement GitHub « publication », réservé à `main`. Sans ce secret, rien n'est publié.

Le Finder met en page la fenêtre de l'image disque : il impose une seule taille d'icône et n'offre pas de verre. Le fond est dessiné par `Ressources/fond-installation.swift`, et les places des icônes sont dans `scripts/image-disque.sh`.

## Signature

Toujours signer avec le même certificat auto-signé. Une signature « ad hoc » change à chaque version, et macOS redemande alors l'accès à l'écran ([exemple](https://github.com/agentes-chat/agentes-chat/issues/2288)). Le certificat et sa clé ne vont jamais dans ce dépôt. L'original reste dans `~/Library/Application Support/Captures-signature` : le garder, car une app installée refuse une mise à jour signée autrement.
