import { cubicBezier, mix, spring } from "motion";

export const DUREE = 45;

export type Courbe = (p: number) => number;
export const borne = (v: number, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export const m = mix as (a: number, b: number, p: number) => number;

export const lineaire: Courbe = (p) => p;
export const sortie = cubicBezier(0.16, 1, 0.3, 1);
export const voyage = cubicBezier(0.65, 0, 0.3, 1);
export const depart = cubicBezier(0.5, 0, 0.9, 0.5);

/** Ressort de Motion, lu à un instant donné : le même résultat à chaque rendu. */
const ressort = (duree: number, rebond: number) => {
  const g = spring({ keyframes: [0, 1], visualDuration: duree, bounce: rebond });
  return (s: number) => (s <= 0 ? 0 : g.next(s * 1000).value);
};
const vif = ressort(0.4, 0.28);
const pose = ressort(0.5, 0.14);
export const saut = (t: number, a: number) => vif(t - a);
export const arrive = (t: number, a: number) => pose(t - a);

/** Avancement, de 0 à 1, à partir de `a` et pendant `d` secondes. */
export const av = (t: number, a: number, d: number, c: Courbe = sortie) => c(borne((t - a) / d));
/** Présent entre `a` et `b`. */
export const entre = (t: number, a: number, b: number, entree = 0.2, fin = 0.2) =>
  borne((t - a) / entree) * borne((b - t) / fin);
/** Pression brève autour de `a` : 0, 1, 0. */
export const appui = (t: number, a: number, d = 0.26) => Math.sin(Math.PI * borne((t - a + 0.04) / d));

/** Étapes [instant, ...valeurs] : `c` règle le passage de l'une à l'autre. */
export const trajet = (t: number, etapes: number[][], c: Courbe = voyage): number[] => {
  if (t <= etapes[0][0]) return etapes[0].slice(1);
  for (let i = 1; i < etapes.length; i++) {
    const [u, v] = [etapes[i - 1], etapes[i]];
    if (t < v[0]) {
      const p = c((t - u[0]) / (v[0] - u[0]));
      return u.slice(1).map((x, k) => m(x, v[k + 1], p));
    }
  }
  return etapes[etapes.length - 1].slice(1);
};

/** Plans : [début, fin, x, y, échelle au début, échelle à la fin]. */
type Plan = [number, number, number, number, number, number];
export const PLANS: Plan[] = [
  [0, 3.3, 640, 360, 1.0, 1.05],
  [4.5, 8.3, 852, 293, 1.66, 1.72],
  [9.5, 12.8, 914, 514, 1.7, 1.78],
  [14.2, 18.2, 960, 540, 1.92, 2.04],
  [19.5, 20.0, 853, 330, 1.22, 1.24],
  [21.2, 25.1, 868, 270, 1.55, 1.6],
  [26.2, 26.7, 640, 360, 1.0, 1.01],
  [27.8, 30.9, 445, 480, 1.4, 1.46],
  [31.8, 32.6, 640, 350, 1.04, 1.05],
  [34.0, 35.6, 420, 270, 1.5, 1.54],
  [36.6, 38.5, 660, 380, 1.03, 1.045],
  [39.4, 40.5, 920, 500, 1.4, 1.44],
  [41.6, 45, 1060, 656, 2.4, 2.4],
];

/**
 * Une seule caméra : elle dérive pendant un plan, puis rejoint le suivant sans s'arrêter.
 * Le raccord est un polynôme de degré 5 qui garde la vitesse de part et d'autre.
 */
export const camera = (t: number) => {
  const pose3 = (p: Plan, u: number) => {
    const e = Math.exp(m(Math.log(p[4]), Math.log(p[5]), borne((u - p[0]) / (p[1] - p[0]))));
    return [p[2], p[3], Math.log(e)];
  };
  const pente = (p: Plan) => (Math.log(p[5]) - Math.log(p[4])) / (p[1] - p[0]);
  let v: number[];
  const i = PLANS.findIndex((p) => t <= p[1]);
  const p = PLANS[i < 0 ? PLANS.length - 1 : i];
  if (t >= p[0]) v = pose3(p, t);
  else {
    const q = PLANS[i - 1], d = p[0] - q[1], u = (t - q[1]) / d;
    const a = pose3(q, q[1]), b = pose3(p, p[0]);
    const s = u * u * u * (10 - 15 * u + 6 * u * u);
    const h0 = u - 6 * u ** 3 + 8 * u ** 4 - 3 * u ** 5, h1 = -4 * u ** 3 + 7 * u ** 4 - 3 * u ** 5;
    v = a.map((x, k) => m(x, b[k], s));
    v[2] += d * (h0 * pente(q) + h1 * pente(p));
  }
  const s = Math.exp(v[2]);
  // Le cadre ne sort jamais du bureau.
  return { x: borne(v[0], 640 / s, 1280 - 640 / s), y: borne(v[1], 360 / s, 720 - 360 / s), s };
};
