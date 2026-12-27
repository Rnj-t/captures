# Captures

Une petite app macOS pour prendre, ranger et retrouver ses captures d'écran, dans une interface flottante en Liquid Glass.

> **État : début du développement.** La capture fonctionne, une carte confirme chaque image, et un plateau les range par jour, une recherche les retrouve par leurs mots et un aperçu les montre en grand. La désinstallation retire tout ce que l'app a créé. Les images reçues par AirDrop peuvent rejoindre vos captures.

## Ce que l'app fera

- Capturer une zone avec `⇧⌘2` (modifiable), et un écran, une fenêtre ou une zone depuis la capsule flottante.
- Ranger les captures dans le dossier de votre choix, et les retrouver par les mots qu'elles contiennent.
- Les copier, les épingler ou les glisser vers une autre app.
- Ranger au même endroit les images envoyées par AirDrop depuis un iPhone.
- Se désinstaller proprement, sans rien laisser derrière elle.

Le texte des images est lu sur le Mac, sans envoi en ligne.

## Installer

Il faut macOS 26 ou plus récent. Xcode n'est pas nécessaire.

1. Téléchargez `Captures.dmg` dans la [dernière version](https://github.com/Rnj-t/captures/releases/latest), ouvrez-le et glissez Captures dans Applications.
2. Au premier lancement, macOS bloque l'app, car elle n'est pas contrôlée par Apple. Pour l'ouvrir : Réglages Système > Confidentialité et sécurité > « Ouvrir quand même ».

L'app cherche ensuite elle-même les nouvelles versions et vous les propose. Rien ne se télécharge ni ne se relance sans votre clic. C'est sa seule connexion : elle interroge GitHub et n'envoie aucune de vos données.

## Désinstaller

Clic droit sur la capsule, « Réglages », puis « Désinstaller… ». L'app retire ses fichiers, ses autorisations et elle-même, et vous laisse garder ou supprimer vos captures.

Si vous avez déjà jeté l'app à la corbeille, ouvrez « Désinstaller Captures », fourni dans `Captures.dmg` : il retire ce qui est resté. macOS le bloque à la première ouverture, comme l'app.

## Construire soi-même

Avec Xcode 26 ou plus récent. Une app construite ainsi ne propose pas de mise à jour.

```bash
scripts/construire.sh && open build/Captures.app
```

Un clic droit sur la capsule permet de quitter.

## Documentation

- [Décisions de conception](docs/decisions.md)
- [Architecture](docs/architecture.md)
- [Film de présentation](film/README.md)
- [Règles de travail](CLAUDE.md)

## Inspiration

L'idée de départ vient de [Tray](https://github.com/zachpogrob/tray-mac). Aucun code n'en est repris.
