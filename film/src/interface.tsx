import type { CSSProperties, PropsWithChildren } from "react";
import { staticFile } from "remotion";
import { av, borne, m, saut, voyage } from "./outils";

export const ENCRE = "#11191e";
export const BLEU = "#0a5fd6";
const GRIS = "#3c4a52";
const image = (nom: string) => `url(${staticFile(`images/${nom}`)})`;

/** Élément placé dans le bureau, de 1280 × 720. */
export const Pose: React.FC<PropsWithChildren<{
  x?: number; y?: number; l?: number; h?: number; o?: number; e?: number; r?: number; origine?: string; style?: CSSProperties;
}>> = ({ x = 0, y = 0, l, h, o = 1, e = 1, r = 0, origine, style, children }) =>
  o <= 0.001 ? null : (
    <div style={{
      position: "absolute", left: 0, top: 0, width: l, height: h, opacity: Math.min(1, o),
      transform: `translate(${x}px, ${y}px) scale(${e}) rotate(${r}deg)`, transformOrigin: origine, ...style,
    }}>
      {children}
    </div>
  );

const VERRE: CSSProperties = {
  color: ENCRE,
  backgroundColor: "rgba(247,251,252,.74)",
  backdropFilter: "blur(16px) saturate(1.8)",
  boxShadow:
    "0 18px 50px -12px rgba(16,42,54,.3), 0 3px 10px -3px rgba(16,42,54,.3), inset 1.5px 1.5px 1px -.5px rgba(255,255,255,.95), inset -1.5px -1.5px 1px -.5px rgba(255,255,255,.95)",
};
type PoseProps = React.ComponentProps<typeof Pose>;
export const Verre: React.FC<PoseProps> = ({ style, ...p }) => <Pose {...p} style={{ ...VERRE, ...style }} />;

export const Trait: React.FC<{ d: string; t?: number; e?: number }> = ({ d, t = 20, e = 1.8 }) => (
  <svg width={t} height={t} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={e} strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}>
    <path d={d} />
  </svg>
);
export const D = {
  viseur: "M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M12 8.5v7M8.5 12h7",
  chevron: "M6 14.5l6-6 6 6",
  ecran: "M5 4.5h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-8a2 2 0 0 1 2-2zM9 20h6M12 16.5V20",
  fenetre: "M5.5 4.5h13A2.5 2.5 0 0 1 21 7v10a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17V7a2.5 2.5 0 0 1 2.5-2.5zM3 9h18",
  copier: "M9 9h9a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-7a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2zM15 9V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h1",
  corbeille: "M4.5 7h15M9.5 7V5a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v2M6.5 7l.8 11.2a2 2 0 0 0 2 1.8h5.4a2 2 0 0 0 2-1.8L17.5 7M10.3 11v5M13.7 11v5",
  epingle: "M9 4h6M10 4v6l-3 3.5h10L14 10V4M12 13.500V20",
  loupe: "M17.5 11a6.5 6.500 0 1 1-13 0a6.5 6.5 0 0 1 13 0zM16 16l4 4",
};

const COURBE =
  "M69 547C190 520 230 424 342 424C455 424 490 506 593 506C720 506 830 279 974 279C990 279 1000 283 1008 286C1024 292 1040 295 1056 295C1120 295 1150 215 1212 205";
/** La fenêtre du graphique. Vectorielle : elle reste nette quand la caméra s'approche. */
export const Graphe: React.FC<{ trace?: number }> = ({ trace = 1 }) => {
  const x = 69 + 1160 * trace, point = borne((trace - 0.8) / 0.12);
  return (
    <svg viewBox="0 0 1280 760" width="100%" height="100%" preserveAspectRatio="none" style={{ display: "block", borderRadius: "inherit" }}>
      <defs><clipPath id={`trace${Math.round(trace * 1e4)}`}><rect x="0" y="0" width={trace >= 1 ? 1280 : x} height="760" /></clipPath></defs>
      <rect width="1280" height="760" fill="#fff" />
      <text x="68" y="106" fontSize="50" fontWeight="650" letterSpacing="-.8" fill={ENCRE}>Visites par semaine</text>
      <text x="1212" y="94" fontSize="38" textAnchor="end" fill="#5a676e">Novembre</text>
      {[226, 367, 506, 647].map((y) => <path key={y} d={`M69 ${y}H1212`} stroke="#e1e7e9" strokeWidth="3" />)}
      <g clipPath={`url(#trace${Math.round(trace * 1e4)})`}>
        <path d={`${COURBE}V647H69Z`} fill="#1c7c80" fillOpacity=".17" />
        <path d={COURBE} fill="none" stroke="#1c7c80" strokeWidth="12" />
      </g>
      <circle cx="1008" cy="286" r={20 * point} fill="#fff" stroke="#dd6f58" strokeWidth={12 * point} />
    </svg>
  );
};

export const Vue: React.FC<{ nom: string; plein?: boolean }> = ({ nom, plein }) =>
  nom === "graphe" ? (
    <div style={{ width: "100%", height: "100%", borderRadius: "inherit" }}><Graphe /></div>
  ) : (
    <div style={{ width: "100%", height: "100%", borderRadius: "inherit", backgroundImage: image(nom), backgroundSize: plein ? "cover" : "100% 100%", backgroundPosition: "center" }} />
  );

export const Coins: React.FC<{ trait: number; bras: number; rayon: number; couleur: string; marge?: number }> = ({ trait, bras, rayon, couleur, marge = 0 }) => (
  <div style={{ position: "absolute", inset: -marge }}>
    {(["TopLeft", "TopRight", "BottomLeft", "BottomRight"] as const).map((c) => {
      const v = c.startsWith("Top") ? "Top" : "Bottom", h = c.endsWith("Left") ? "Left" : "Right", b = `${trait}px solid ${couleur}`;
      return <span key={c} style={{ position: "absolute", [v.toLowerCase()]: 0, [h.toLowerCase()]: 0, width: bras, height: bras, boxSizing: "border-box", [`border${v}`]: b, [`border${h}`]: b, [`border${c}Radius`]: rayon }} />;
    })}
  </div>
);

export const AirDrop: React.FC<{ t: number }> = ({ t }) => (
  <svg width={t} height={t} viewBox="-5 -5 34 34" style={{ display: "block", flex: "none", borderRadius: "24%", backgroundImage: "linear-gradient(#55b4ff,#0a6cff)" }}>
    <g fill="none" stroke="#fff" strokeWidth="1.8" strokeLinecap="round">
      <path d="M5.84 20.48A10 10 0 1 1 18.16 20.48" /><path d="M7.57 18.27A7.2 7.2 0 1 1 16.43 18.27" /><path d="M9.29 16.07A4.4 4.4 0 1 1 14.71 16.07" />
    </g>
    <circle cx="12" cy="12.6" r="2" fill="#fff" />
  </svg>
);

export const Icone: React.FC<{ t: number; fond: number }> = ({ t, fond }) => (
  <svg width={t} height={t} viewBox="0 0 1024 1024" style={{ display: "block", opacity: fond }}>
    <defs><linearGradient id="bleu" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="#4fb8ff" /><stop offset="1" stopColor="#0a5fe6" /></linearGradient></defs>
    <rect width="1024" height="1024" rx="230" fill="url(#bleu)" />
    <path fill="#e3f3ff" d="M330 330H694V694H330Z" /><path fill="#2f8cf7" d="M330 592L454 483L592 694H330Z" /><path fill="#0b4fc4" d="M439 694L585 541L694 636V694Z" />
    <circle fill="#fc3" cx="585" cy="446" r="42" />
    <path fill="#fff" fillRule="evenodd" d="M396 300H628A96 96 0 0 1 724 396V628A96 96 0 0 1 628 724H396A96 96 0 0 1 300 628V396A96 96 0 0 1 396 300ZM396 330H628A66 66 0 0 1 694 396V628A66 66 0 0 1 628 694H396A66 66 0 0 1 330 628V396A66 66 0 0 1 396 330Z" />
  </svg>
);

/** Nombre de la capsule : l'ancien sort par le haut, le nouveau entre par le bas. */
export const Nombre: React.FC<{ t: number; pas: [number, number][] }> = ({ t, pas }) => {
  let i = 0;
  pas.forEach(([a], k) => { if (t >= a) i = k; });
  const p = i ? av(t, pas[i][0], 0.35) : 1;
  return (
    <span style={{ position: "relative", width: 12, height: 22, lineHeight: "22px" }}>
      {p < 1 && <span style={{ position: "absolute", inset: 0, opacity: 1 - p, transform: `translateY(${-12 * p}px)` }}>{pas[i - 1][1]}</span>}
      <span style={{ position: "absolute", inset: 0, opacity: p, transform: `translateY(${12 * (1 - p)}px)` }}>{pas[i][1]}</span>
    </span>
  );
};

const Rond: React.FC<PropsWithChildren<{ plein?: boolean }>> = ({ plein, children }) => (
  <span style={{ width: 40, height: 40, borderRadius: 20, display: "grid", placeItems: "center", background: plein ? BLEU : undefined, color: plein ? "#fff" : undefined }}>{children}</span>
);
export const Bouton: React.FC<PropsWithChildren<{ plein?: boolean; e?: number; large?: boolean }>> = ({ plein, e = 1, large, children }) => (
  <span style={{ height: 44, flex: large ? 1 : undefined, borderRadius: 22, padding: large ? 0 : "0 16px", display: "grid", placeItems: "center", fontSize: 14, fontWeight: 600, whiteSpace: "nowrap", background: plein ? BLEU : "rgba(18,38,48,.09)", color: plein ? "#fff" : ENCRE, transform: `scale(${e})` }}>{children}</span>
);

export const PiedCarte: React.FC = () => (
  <div style={{ position: "absolute", left: 16, right: 10, bottom: 8, height: 44, display: "flex", alignItems: "center", fontSize: 14, fontWeight: 600 }}>
    <span style={{ flex: 1 }}>Enregistrée</span>
    <Rond><Trait d={D.epingle} t={18} /></Rond><Rond><Trait d={D.corbeille} t={18} /></Rond><Rond plein><Trait d={D.copier} t={18} /></Rond>
  </div>
);

export const PiedRecue: React.FC = () => (
  <>
    <div style={{ position: "absolute", left: 18, right: 18, top: 262, display: "flex", alignItems: "center", gap: 12 }}>
      <AirDrop t={34} />
      <span style={{ display: "flex", flexDirection: "column", gap: 1 }}><b style={{ fontSize: 16, fontWeight: 600 }}>Image reçue par AirDrop</b><span style={{ fontSize: 14, color: GRIS }}>Rangée dans Captures</span></span>
    </div>
    <div style={{ position: "absolute", left: 16, right: 16, bottom: 14, display: "flex", gap: 8 }}><Bouton large>Annuler</Bouton><Bouton large plein>Copier</Bouton></div>
  </>
);

/** Barre du haut du plateau : recherche et filtres. */
export const TetePlateau: React.FC<{ t: number; lettres: number[]; champ: number }> = ({ t, lettres, champ }) => {
  const n = lettres.filter((a) => t >= a).length, mot = "total".slice(0, n);
  const curseur = t > champ && (Math.floor((t - (lettres.filter((a) => t >= a).pop() ?? champ)) / 0.5) % 2 === 0);
  return (
    <>
      <div style={{ position: "absolute", left: 14, right: 14, top: 14, height: 44, borderRadius: 22, background: "rgba(18,38,48,.09)", display: "flex", alignItems: "center", gap: 9, padding: "0 15px", fontSize: 15 }}>
        <span style={{ color: GRIS, display: "flex" }}><Trait d={D.loupe} t={18} /></span>
        <span style={{ fontWeight: 600, marginRight: n ? -7 : -8 }}>{mot}</span>
        <span style={{ width: 2, height: 20, borderRadius: 1, background: BLEU, opacity: curseur ? 1 : 0 }} />
        {!n && <span style={{ color: GRIS, marginLeft: -7 }}>Rechercher un mot dans l’image</span>}
      </div>
      <div style={{ position: "absolute", left: 14, top: 66, display: "flex", gap: 4, fontSize: 13, fontWeight: 500, lineHeight: "32px", color: GRIS }}>
        {["Tout", "Aujourd’hui", "Épinglées"].map((x, i) => <span key={x} style={{ padding: "0 13px", borderRadius: 16, background: i ? undefined : "rgba(18,38,48,.14)", color: i ? undefined : ENCRE }}>{x}</span>)}
      </div>
    </>
  );
};

/** Titre du film : les mots montent l'un après l'autre derrière un cache. */
export const Titre: React.FC<{ t: number; a: number; b: number; texte: string }> = ({ t, a, b, texte }) => {
  if (t < a || t > b) return null;
  const f = av(t, b - 0.28, 0.28, (p) => p * p);
  return (
    <div style={{ position: "absolute", left: 56, top: 592, fontSize: 57, lineHeight: "76px", fontWeight: 650, letterSpacing: "-.028em", whiteSpace: "pre", color: "#fff", display: "flex", opacity: 1 - f, transform: `translateY(${-22 * f}px)` }}>
      {texte.split(" ").map((mot, i) => {
        const p = a < 0 ? 1 : av(t, a + i * 0.07, 0.7);
        return <span key={i} style={{ overflow: "hidden", padding: "0 3px", margin: "0 -3px" }}><span style={{ display: "inline-block", transform: `translateY(${76 * (1 - p)}px)` }}>{mot + " "}</span></span>;
      })}
    </div>
  );
};

export const Telephone: React.FC<{ t: number; envoi: number }> = ({ t, envoi }) => {
  const p = av(t, envoi, 0.45), touche = Math.sin(Math.PI * borne((t - envoi + 0.3) / 0.4));
  return (
    <>
      <div style={{ position: "absolute", inset: 0, borderRadius: 42, background: "#0b1013", boxShadow: "0 30px 60px -20px rgba(8,20,28,.6), inset 0 0 0 1.5px #4b565c" }} />
      <div style={{ position: "absolute", inset: 8, borderRadius: 35, overflow: "hidden", background: "#eef3f5", color: ENCRE }}>
        <div style={{ position: "absolute", left: 20, top: 11, fontSize: 12, fontWeight: 600 }}>9:41</div>
        <div style={{ position: "absolute", left: 69, top: 9, width: 70, height: 20, borderRadius: 10, background: "#0b1013" }} />
        <svg style={{ position: "absolute", right: 16, top: 14 }} width="24" height="12" viewBox="0 0 24 12"><rect x=".6" y=".6" width="20" height="10.8" rx="3.200" fill="none" stroke={ENCRE} strokeOpacity=".45" strokeWidth="1.100" /><rect x="2.2" y="2.2" width="16.800" height="7.600" rx="1.800" fill={ENCRE} /><path d="M22 4v4c1-.4 1.500-1.200 1.500-2S23 4.400 22 4z" fill={ENCRE} fillOpacity=".5" /></svg>
        <div style={{ position: "absolute", left: 14, top: 62, width: 180, height: 130, borderRadius: 14, transform: `scale(${1 - 0.06 * touche})`, opacity: 1 - 0.55 * p }}><Vue nom="carte.jpg" /></div>
        <div style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: 190, borderRadius: "26px 26px 0 0", background: "#fff", boxShadow: "0 -8px 24px -12px rgba(16,42,54,.25)" }}>
          <div style={{ position: "absolute", left: 87, top: 8, width: 34, height: 4, borderRadius: 2, background: "#c8d0d3" }} />
          <div style={{ position: "absolute", left: 0, right: 0, top: 36, display: "flex", flexDirection: "column", alignItems: "center", gap: 9, fontSize: 15, fontWeight: 600, transform: `scale(${1 - 0.1 * touche})` }}><AirDrop t={62} />AirDrop</div>
          <div style={{ position: "absolute", left: 104 - 34, top: 67 - 34, width: 68, height: 68, borderRadius: 34, border: `2px solid ${BLEU}`, opacity: borne((t - envoi) / 0.05) * (1 - av(t, envoi, 0.7)), transform: `scale(${m(0.9, 1.9, av(t, envoi, 0.7))})` }} />
          <div style={{ position: "absolute", left: 70, bottom: 9, width: 68, height: 4, borderRadius: 2, background: "#0b1013" }} />
        </div>
      </div>
    </>
  );
};

/** Le viseur du bouton + devient l'icône. */
export const Logo: React.FC<{ t: number; a: number; x: number; y: number; e: number }> = ({ t, a, x, y, e }) => {
  if (t < a) return null;
  const p = av(t, a + 0.16, 0.72, voyage), fond = borne((t - a - 0.66) / 0.16), nom = av(t, a + 0.95, 0.7), bas = av(t, a + 1.3, 0.7);
  const rayon = m(28 * e, 1500, av(t, a, 0.6, (u) => u * u));
  const c = m(16 * e, 200 * 0.734, p), cx = m(x, 640, p), cy = m(y, 278, p), souffle = 1 + 0.024 * (t - a);
  return (
    <>
      <div style={{ position: "absolute", inset: 0, background: "linear-gradient(170deg,#f7fbfc,#dfeaee)", clipPath: `circle(${rayon}px at ${x}px ${y}px)` }} />
      <div style={{ position: "absolute", inset: 0, transform: `scale(${souffle})`, transformOrigin: "640px 340px" }}>
        <div style={{ position: "absolute", left: 540, top: 178, transform: `scale(${m(0.62, 1, saut(t, a + 0.62))})`, filter: "drop-shadow(0 24px 34px rgba(10,60,140,.28))" }}><Icone t={200} fond={fond} /></div>
        <div style={{ position: "absolute", left: cx - c / 2, top: cy - c / 2, width: c, height: c }}>
          <Coins trait={m(1.8 * e * 0.8, 12.5, p)} bras={c * 0.27} rayon={c * m(0.13, 0.19, p)} couleur={`rgb(${[17, 25, 30].map((v) => Math.round(m(v, 255, fond))).join()})`} />
        </div>
        <div style={{ position: "absolute", left: 0, width: 1280, top: 400, textAlign: "center", color: ENCRE, overflow: "hidden", height: 96 }}>
          <div style={{ fontSize: 78, lineHeight: "92px", fontWeight: 650, letterSpacing: "-.035em", transform: `translateY(${96 * (1 - nom)}px)` }}>Captures</div>
        </div>
        <div style={{ position: "absolute", left: 0, width: 1280, top: 502, textAlign: "center", fontSize: 25, fontWeight: 500, color: GRIS, opacity: bas, transform: `translateY(${14 * (1 - bas)}px)` }}>Pour Mac, à partir de macOS 26</div>
      </div>
    </>
  );
};
