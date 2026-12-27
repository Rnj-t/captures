# Film de présentation

Plan-séquence de 45 s, en 1920 × 1080 à 60 images par seconde, fait avec [Remotion](https://www.remotion.dev). Les courbes d'animation viennent de [Motion](https://motion.dev).

L'interface est redessinée d'après l'app : ce n'est pas un enregistrement d'écran. Les images montrées sont fictives.

## Produire le film

Il faut Node.js, Python 3 avec NumPy, FFmpeg et FluidSynth, avec la banque de sons FluidR3 (`apt install fluidsynth fluid-soundfont-gm`). Si elle est ailleurs, donner son chemin dans la variable `BANQUE`.

```bash
cd film
npm ci
npm run sons
npm run rendu
```

Le film est écrit dans `out/captures-film.mp4`. `npm run studio` l'ouvre pour le modifier.

## Où changer quoi

| Fichier | Contenu |
|---|---|
| `src/reperes.json` | L'instant de chaque action. L'image et le son le lisent tous les deux |
| `src/outils.ts` | La caméra et les courbes |
| `src/Film.tsx` | Le déroulé |
| `src/interface.tsx` | Les éléments dessinés |
| `outils/musique.py` | La musique, note par note |
| `outils/sons.py` | Les bruitages et le mixage |

## Licences

- Remotion est gratuit pour une personne et pour une entreprise de trois personnes au plus. Au-delà, une [licence](https://www.remotion.dev/license) est nécessaire.
- Les bruitages viennent de Pixabay ([licence](https://pixabay.com/service/license-summary/)). Ils ne sont pas dans le dépôt : `npm run sons` les récupère.
- La musique est originale. Elle est jouée avec la banque FluidR3, sous licence MIT.
- Police Inter, sous licence SIL OFL.
