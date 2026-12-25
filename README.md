# Captures

Une petite app macOS pour prendre, ranger et retrouver ses captures d'écran, dans une interface flottante en Liquid Glass.

> **État : début du développement.** La capsule flottante s'affiche ; la capture n'est pas encore disponible.

## Ce que l'app fera

- Capturer une zone ou l'écran entier, avec `⇧⌘2` ou depuis la capsule flottante.
- Ranger les captures dans le dossier de votre choix, et les retrouver par les mots qu'elles contiennent.
- Les copier, les épingler ou les glisser vers une autre app.
- Ranger au même endroit les images envoyées par AirDrop depuis un iPhone.
- Se désinstaller proprement, sans rien laisser derrière elle.

Le texte des images est lu sur le Mac, sans envoi en ligne.

## Prérequis

- macOS 26 ou plus récent
- Xcode 26 ou plus récent pour compiler

## Essayer

```bash
scripts/construire.sh && open build/Captures.app
```

Un clic droit sur la capsule permet de quitter.

## Documentation

- [Décisions de conception](docs/decisions.md)
- [Architecture](docs/architecture.md)
- [Règles de travail](CLAUDE.md)

## Inspiration

L'idée de départ vient de [Tray](https://github.com/zachpogrob/tray-mac). Aucun code n'en est repris.
