# Règles de travail

App macOS native, en Swift, macOS 26 minimum. Lire `docs/decisions.md` et `docs/architecture.md` avant de coder.

## Procédure, à suivre pour chaque demande

1. Proposer le parcours dans Canvas.
2. Attendre la validation de l'utilisateur.
3. Une fois le parcours validé, mettre à jour Linear : le ticket existant s'il traite déjà le sujet, sinon un nouveau ticket.
4. Coder seulement ensuite.

Avant la validation : ni Linear, ni `docs/decisions.md`, ni code.

## Suivi

- Le travail est suivi dans le projet Linear « Captures » (tickets `MAC-…`).
- Le design est défini dans la maquette Canvas « Captures flottantes en Liquid Glass ».
- Chaque décision validée est reportée dans Canvas, dans Linear et dans `docs/decisions.md`.

## Code

- Une branche par ticket, avec l'identifiant du ticket dans le nom.
- Interface et documentation en français.
- Aucun code repris de Tray (`zachpogrob/tray-mac`) : aucune licence n'y a été trouvée.
- Un ticket est terminé quand ses critères « Fait quand » sont vérifiés. Dire clairement ce qui n'a pas été essayé sur un vrai Mac.

## Dépôt public

Ne jamais y mettre de certificat, de clé, de capture d'écran personnelle, ni de lien privé.
