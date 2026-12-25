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
| Suppression | `FileManager.trashItem` |

Aucune dépendance externe n'est prévue.

## Règles de légèreté

- Réagir aux événements, sans minuteur permanent.
- Ne garder en mémoire que les vignettes ; lire l'original à l'ouverture.
- Lire le texte d'une image une seule fois.
- Réserver le verre à la capsule, au plateau et aux cartes, sans l'appliquer à chaque vignette.

## Données

- Les captures sont des images ordinaires, dans le dossier choisi. Elles restent lisibles sans l'app.
- L'index et les vignettes peuvent être reconstruits à partir des images.
- Tout fichier créé par l'app hors de ce dossier doit être ajouté à la désinstallation dans la même modification.

## Signature

Toujours signer avec le même certificat auto-signé. Une signature « ad hoc » change à chaque version, et macOS redemande alors l'accès à l'écran ([exemple](https://github.com/agentes-chat/agentes-chat/issues/2288)). Le certificat et sa clé ne vont jamais dans ce dépôt.
