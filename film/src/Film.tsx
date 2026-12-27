import type { CSSProperties } from "react";
import { AbsoluteFill, Audio, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import {
  BLEU, Bouton, Coins, D, ENCRE, Graphe, Logo, Nombre, PiedCarte, PiedRecue, Pose, Telephone, TetePlateau, Titre, Trait, Verre, Vue,
} from "./interface";
import { appui, arrive, av, borne, camera, depart, entre, m, saut, trajet, voyage } from "./outils";
import R from "./reperes.json";

const OMBRE = "0 30px 70px -20px rgba(16,42,54,.5)";
const FEN = [600, 110, 520, 309];
const CAPSULE = [1117, 641, 40, 26];
/** Tuiles du plateau : image, x, y, largeur, hauteur. */
const TUILES: [string, number, number, number, number][] = [
  ["graphe", 14, 138, 173, 103], ["messages.jpg", 14, 251, 173, 247], ["palette.jpg", 197, 138, 173, 173], ["code.jpg", 197, 321, 173, 108],
];
const PLATEAU = [856, 46];
const TUILE_FACTURE = [14, 138, 173, 226];
const surPlateau = (r: number[]) => [PLATEAU[0] + r[0], PLATEAU[1] + r[1], r[2], r[3]];
const APERCU = [440, 73, 400, 522];
const DANS_NOTE = [96, 206, 152, 198];

const Rect: React.FC<{ r: number[]; o?: number; e?: number; rot?: number; rayon?: number; ombre?: string; style?: CSSProperties; children?: React.ReactNode }> = ({ r, o = 1, e = 1, rot = 0, rayon = 14, ombre, style, children }) => (
  <Pose x={r[0]} y={r[1]} l={r[2]} h={r[3]} o={o} e={e} r={rot} style={{ borderRadius: rayon, boxShadow: ombre, ...style }}>{children}</Pose>
);

/** Trajet courbe d'une image vers la capsule. */
const versCapsule = (t: number, a: number, d: number, de: number[]) => {
  const p = av(t, a, d, voyage), r = de.map((v, i) => m(v, CAPSULE[i], p));
  r[1] -= 40 * Math.sin(Math.PI * p) * (1 - p);
  return r;
};

const Bureau: React.FC<{ t: number; e: number }> = ({ t, e }) => {
  // Zone
  const zone = av(t, R.traceDebut, R.traceFin - R.traceDebut, voyage), viser = entre(t, 2.5, R.traceFin + 0.3, 0.25, 0.12);
  const lz = Math.max(2, FEN[2] * zone), hz = Math.max(2, FEN[3] * zone);
  // Carte d'arrivée
  const CARTE = [972, 406, 260, 154];
  const image = t < 11 ? trajet(t, [[R.traceFin + 0.3, ...FEN], [8.35, ...FEN], [R.carte, ...CARTE]]) : versCapsule(t, R.capsule1 - 0.55, 0.55, CARTE);
  const leve = av(t, R.traceFin + 0.3, 0.3) * (1 - av(t, 8.35, 0.6, voyage));
  const carte = arrive(t, R.carte - 0.35), finCarte = av(t, R.capsule1 - 0.6, 0.25, depart);
  // Options du bouton +
  const finOptions = 18.0;
  const option = (a: number) => arrive(t, a) * (1 - av(t, finOptions, 0.22, depart));
  const survol = (a: number, b: number) => entre(t, a, b, 0.12, 0.12);
  // Plateau
  const ouvert = arrive(t, R.ouvrir), plie = av(t, 35.5, 0.32, depart), tri = av(t, R.trouvee, 0.6, voyage);
  // Aperçu
  const F = surPlateau(TUILE_FACTURE);
  const montre = arrive(t, R.apercu), ferme = av(t, R.rangee, 0.5, voyage);
  const voile = av(t, R.apercu, 0.3) * (1 - av(t, R.rangee, 0.35, voyage));
  const aperture = t < R.rangee ? montre : 1 - ferme;
  const apercu = F.map((v, i) => m(v, APERCU[i], aperture));
  const enApercu = t >= R.apercu && t < R.rangee + 0.5;
  // Glisser vers la note
  const G = [F[0], F[1], F[2], F[3]];
  const glisse = trajet(t, [[R.saisir + 0.1, ...G], [R.depose - 0.05, DANS_NOTE[0] + 8, DANS_NOTE[1] - 8, 140, 183], [R.depose + 0.25, ...DANS_NOTE]]);
  glisse[1] -= 46 * Math.sin(Math.PI * av(t, R.saisir + 0.1, R.depose - R.saisir - 0.15, voyage));
  const penche = -7 * Math.sin(Math.PI * av(t, R.saisir, R.depose - R.saisir, voyage));
  // iPhone
  const tel = arrive(t, R.telephone), finTel = av(t, 38.6, 0.5, depart);
  const RECUE = [936, 242, 292, 236];
  const photo = t < R.recue + 0.6 ? trajet(t, [[R.envoi + 0.1, 720, 252, 180, 130], [R.recue + 0.1, ...RECUE]]) : versCapsule(t, R.capsule2 - 0.55, 0.55, RECUE);
  if (t < R.recue + 0.2) photo[1] -= 60 * Math.sin(Math.PI * av(t, R.envoi + 0.1, R.recue - R.envoi, voyage));
  const recue = arrive(t, R.recue - 0.2), finRecue = av(t, R.capsule2 - 0.6, 0.25, depart);
  // Capsule
  const gonfle = 1 + 0.09 * (appui(t, R.capsule1, 0.34) + appui(t, R.capsule2, 0.34)) - 0.06 * appui(t, R.ouvrir - 0.08);
  const message = (a: number, b: number) => arrive(t, a) * (1 - av(t, b, 0.25, depart));
  const messages: [string, number, number][] = [["Texte copié", R.copier + 0.08, 31.6], ["Capture déposée", R.depose + 0.1, 36.0]];
  // Pointeur
  const c = trajet(t, [
    [0, 560, 560], [2.2, 575, 520], [3.0, 575, 505], [4.3, FEN[0], FEN[1]], [R.traceDebut, FEN[0], FEN[1]], [R.traceFin, FEN[0] + FEN[2], FEN[1] + FEN[3]],
    [7.2, 1120, 419], [8.6, 900, 560], [13.6, 880, 590], [14.75, 1060, 658], [15.4, 1060, 658], [16.05, 1050, 547], [16.6, 1050, 547], [17.0, 1049, 605], [17.75, 1049, 605],
    [18.7, 1180, 660], [19.7, 1180, 660], [R.champ - 0.1, 1010, 84], [21.3, 1010, 84], [22.6, 1130, 330], [23.4, 1130, 330], [25.35, 960, 376], [25.9, 960, 376],
    [27.0, 880, 440], [28.6, 790, 500], [R.copier - 0.1, 712, 638], [30.4, 712, 638], [31.7, 960, 376], [R.saisir + 0.1, 960, 374], [R.depose - 0.05, 182, 366], [34.6, 182, 366], [35.9, 470, 470],
  ]);
  const clics = [R.ouvrir - 0.08, R.champ, R.apercu - 0.08, R.copier];
  const tenu = entre(t, R.traceDebut, R.traceFin, 0.08, 0.08) + entre(t, R.saisir - 0.05, R.depose, 0.08, 0.08);
  const presse = clics.reduce((s, a) => s + appui(t, a, 0.2), 0) + 0.8 * tenu;
  const croix = entre(t, 2.45, R.traceFin + 0.25, 0.12, 0.12), taille = 0.82 / Math.sqrt(e);

  return (
    <>
      <Pose l={1280} h={720} style={{ backgroundImage: `url(${staticFile("images/fond.jpg")})`, backgroundSize: "cover", backgroundPosition: "center" }} />
      <Pose x={60} y={60} l={500} h={368} style={{ borderRadius: 12, boxShadow: OMBRE, backgroundImage: `url(${staticFile("images/note.png")})`, backgroundSize: "500px 406px" }} />
      <Rect r={DANS_NOTE} o={entre(t, R.saisir + 0.7, R.depose + 0.05, 0.25, 0.1)} rayon={16} style={{ border: `2px dashed ${BLEU}`, background: "rgba(10,95,214,.07)", boxSizing: "border-box" }} />
      <Rect r={FEN} rayon={12} ombre={OMBRE}><Graphe trace={m(0.3, 1, av(t, 0, 1.5, voyage))} /></Rect>

      {t >= R.depose - 0.05 && <Rect r={glisse} rayon={12} ombre="0 10px 26px -10px rgba(8,20,28,.4)" e={1 + 0.03 * appui(t, R.depose + 0.2, 0.3)}><Vue nom="facture.jpg" /></Rect>}

      {/* Messages, bouton + et ses options, capsule */}
      {messages.map(([x, a, b]) => t >= a && (
        <Verre key={x} h={56} y={628} o={borne((t - a) / 0.12) * message(a, b)} e={m(0.85, 1, message(a, b))} origine="100% 50%" style={{ left: "auto", right: 1280 - 1022, borderRadius: 28, padding: "0 20px", display: "flex", alignItems: "center", fontSize: 14, fontWeight: 600, whiteSpace: "nowrap" }}>{x}</Verre>
      ))}
      {([["Écran", D.ecran, R.ecran, 512, 15.95, 16.7], ["Fenêtre", D.fenetre, R.fenetre, 570, 16.85, 17.85]] as const).map(([x, d, a, y, s1, s2]) => {
        const p = option(a);
        return t >= a && (
          <Verre key={x} y={y + (656 - y - 24) * (1 - p) * 0.7} h={48} o={borne(p * 2.2 - 0.2)} e={m(0.45, 1, p) + 0.04 * survol(s1, s2)} origine="100% 50%" style={{ left: "auto", right: 1280 - 1088, borderRadius: 24, padding: "0 16px", display: "flex", alignItems: "center", gap: 10, fontSize: 15, fontWeight: 600, backgroundColor: `rgba(247,251,252,${0.74 + 0.24 * survol(s1, s2)})` }}>{x}<Trait d={d} /></Verre>
        );
      })}
      <Verre x={1032} y={628} l={56} h={56} e={1 + 0.09 * entre(t, 14.7, finOptions, 0.15, 0.2)} style={{ borderRadius: 28, display: "grid", placeItems: "center" }}><Trait d={D.viseur} t={24} /></Verre>
      <Verre x={1098} y={628} l={142} h={56} e={gonfle} style={{ borderRadius: 28, display: "flex", alignItems: "center", justifyContent: "center", gap: 11, fontSize: 16, fontWeight: 600 }}>
        <span style={{ position: "relative", width: 54, height: 30 }}>
          {(() => {
            const n = t >= R.capsule2 ? 2 : t >= R.capsule1 ? 1 : 0, suite = ["messages.jpg", "code.jpg", "palette.jpg", "graphe", "carte.jpg"], p = n ? saut(t, n === 2 ? R.capsule2 : R.capsule1) : 1;
            return suite.slice(n, n + 3).map((x, i) => {
              const place = i - 1 + (1 - p);
              return <span key={x} style={{ position: "absolute", left: 10, top: 0, width: 34, height: 30, borderRadius: 7, overflow: "hidden", boxShadow: "0 0 0 1.5px rgba(255,255,255,.9), 0 3px 8px rgba(0,0,0,.28)", transform: `translateX(${place * 10}px) rotate(${place * 5}deg) scale(${i === 2 ? m(0.7, 1, p) : 1})` }}><Vue nom={x} plein /></span>;
            });
          })()}
        </span>
        <Nombre t={t} pas={[[-1, 7], [R.capsule1, 8], [R.capsule2, 9]]} />
        <span style={{ display: "flex", transform: `rotate(${180 * borne(ouvert) * (1 - plie)}deg)` }}><Trait d={D.chevron} t={14} e={2.4} /></span>
      </Verre>

      {/* Zone tracée */}
      {viser > 0 && t >= R.traceDebut && (
        <Pose x={FEN[0]} y={FEN[1]} l={lz} h={hz} o={viser} style={{ boxShadow: "0 0 0 1.5px #fff, 0 0 0 3000px rgba(0,0,0,.4)" }}>
          <Coins trait={4} bras={Math.min(30, lz / 3, hz / 3)} rayon={9} couleur="#fff" marge={8} />
          <div style={{ position: "absolute", left: "50%", top: hz + 12, transform: "translateX(-50%)", height: 24, padding: "0 9px", borderRadius: 12, background: "rgba(0,0,0,.72)", color: "#fff", fontSize: 12, fontWeight: 600, lineHeight: "24px", fontVariantNumeric: "tabular-nums", whiteSpace: "nowrap" }}>{Math.round(lz)} × {Math.round(hz)}</div>
        </Pose>
      )}
      <Pose l={1280} h={720} o={t < R.traceDebut ? 0.4 * viser : 0} style={{ background: "#000" }} />
      <Rect r={FEN} rayon={12} o={0.9 * borne((t - R.traceFin - 0.28) / 0.03) * (1 - av(t, R.traceFin + 0.31, 0.4))} style={{ background: "#fff" }} />

      {/* Carte d'arrivée, puis l'image rejoint la capsule */}
      {t >= R.carte - 0.35 && t < R.capsule1 && <Verre x={964} y={398 + 16 * (1 - carte)} l={276} h={220} o={borne(carte * 1.6) * (1 - finCarte)} e={m(0.92, 1, carte) - 0.06 * finCarte} origine="80% 118%" style={{ borderRadius: 28 }}><PiedCarte /></Verre>}
      {t >= R.traceFin + 0.3 && t < R.capsule1 && <Rect r={image} e={1 + 0.035 * leve} rayon={m(12, 20, av(t, 8.6, 0.5)) * (t > 12 ? m(1, 0.35, av(t, R.capsule1 - 0.5, 0.5)) : 1)} ombre={`0 ${18 + 22 * leve}px ${40 + 30 * leve}px -16px rgba(8,20,28,.55)`}><Vue nom="graphe" /></Rect>}

      {/* Plateau et recherche */}
      {t >= R.ouvrir && plie < 1 && (
        <Verre x={PLATEAU[0]} y={PLATEAU[1]} l={384} h={572} o={borne((t - R.ouvrir) / 0.12) * (1 - plie)} e={m(0.3, 1, ouvert) - 0.12 * plie} origine="80% 107%" style={{ borderRadius: 32, overflow: "hidden" }}>
          <TetePlateau t={t} lettres={R.lettres} champ={R.champ} />
          <Pose x={18} y={110} style={{ fontSize: 13, fontWeight: 600, color: "#3c4a52" }}><span style={{ position: "absolute", opacity: 1 - borne(tri * 3) }}>Aujourd’hui</span><span style={{ opacity: borne(tri * 3 - 2) }}>Hier</span></Pose>
          <Pose x={18} y={510} o={1 - tri} style={{ fontSize: 13, fontWeight: 600, color: "#3c4a52" }}>Hier</Pose>
          {TUILES.map(([n, x, y, l, h], i) => {
            const p = saut(t, R.ouvrir + 0.12 + i * 0.045);
            return <Pose key={n} x={x} y={y + 24 * (1 - p)} l={l} h={h} o={borne(p * 1.5) * (1 - av(t, R.trouvee - 0.05 + i * 0.03, 0.25, depart))} e={1 - 0.14 * tri} style={{ borderRadius: 15 }}><Vue nom={n} /></Pose>;
          })}
          {(t < R.apercu || t >= R.rangee + 0.5) && (
            <Pose x={m(197, TUILE_FACTURE[0], tri)} y={m(538, TUILE_FACTURE[1], tri)} l={173} h={226} o={t > R.saisir + 0.1 ? 0.35 : 1} e={1 + 0.05 * appui(t, R.trouvee + 0.6, 0.4) - 0.03 * appui(t, R.apercu - 0.08, 0.2)} style={{ borderRadius: 15 }}><Vue nom="facture.jpg" /></Pose>
          )}
        </Verre>
      )}

      {/* Aperçu */}
      <Pose l={1280} h={720} o={voile} style={{ background: "rgba(8,20,28,.46)" }} />
      {enApercu && (
        <>
          <Verre x={432} y={65} l={416} h={592} o={borne((aperture - 0.35) / 0.5)} e={m(0.88, 1, aperture)} style={{ borderRadius: 34 }}>
            <div style={{ position: "absolute", left: 14, right: 8, bottom: 8, height: 44, display: "flex", alignItems: "center", gap: 6 }}>
              <span style={{ flex: 1, lineHeight: "18px" }}><b style={{ fontSize: 15, fontWeight: 600 }}>Facture 0042</b><br /><span style={{ fontSize: 13, color: "#3c4a52" }}>Hier à 10:31</span></span>
              <span style={{ width: 34, display: "grid", placeItems: "center" }}><Trait d={D.epingle} t={18} /></span>
              <Bouton e={1 - 0.08 * appui(t, R.copier)}>Copier le texte</Bouton><Bouton plein>Copier</Bouton>
            </div>
          </Verre>
          <Rect r={apercu} rayon={m(15, 26, aperture)} ombre="0 18px 40px -14px rgba(8,20,28,.5)"><Vue nom="facture.jpg" /></Rect>
          {/* Le texte lu dans l'image s'éclaire : le total d'abord, tout le texte à la copie. */}
          {([[27, 41, 346, 42], [27, 100, 150, 52], [27, 180, 346, 32], [27, 228, 346, 32], [27, 276, 346, 32], [27, 343, 346, 48]] as const).map(([x, y, l, h], i) => {
            const total = i === 5, a = total ? R.total : R.copier + 0.05 + i * 0.05, fin = 1 - av(t, 30.8, 0.3);
            return <Pose key={y} x={APERCU[0] + x} y={APERCU[1] + y} l={l * av(t, a, 0.5, voyage)} h={h} o={t < a ? 0 : fin} style={{ borderRadius: 7, background: "rgba(10,95,214,.22)" }} />;
          })}
        </>
      )}
      {t >= R.saisir && t < R.depose - 0.05 && <Rect r={glisse} rot={penche} e={1 + 0.04 * av(t, R.saisir, 0.2)} rayon={14} ombre="0 30px 50px -16px rgba(8,20,28,.6)"><Vue nom="facture.jpg" /></Rect>}

      {/* iPhone et AirDrop */}
      {t >= R.telephone && finTel < 1 && <Pose x={700} y={m(770, 186, tel) + 600 * finTel} l={224} h={462}><Telephone t={t} envoi={R.envoi} /></Pose>}
      {t >= R.recue - 0.2 && t < R.capsule2 && <Verre x={924} y={230 + 16 * (1 - recue)} l={316} h={388} o={borne(recue * 1.6) * (1 - finRecue)} e={m(0.92, 1, recue) - 0.06 * finRecue} origine="80% 110%" style={{ borderRadius: 30 }}><PiedRecue /></Verre>}
      {t >= R.envoi + 0.1 && t < R.capsule2 && <Rect r={photo} rayon={t > R.capsule2 - 0.5 ? m(20, 7, av(t, R.capsule2 - 0.5, 0.5)) : 18} ombre="0 18px 40px -14px rgba(8,20,28,.5)"><Vue nom="carte.jpg" /></Rect>}

      {/* Pointeur */}
      <Pose x={c[0]} y={c[1]} e={taille * (1 - 0.14 * borne(presse))} origine="0 0" o={(1 - croix) * (1 - av(t, 35.9, 0.3))}>
        <svg width="34" height="42" viewBox="2 2 26 32" style={{ display: "block", overflow: "visible", filter: "drop-shadow(0 4px 8px rgba(0,0,0,.3))" }}><path d="M2 2v23l6-5.5 4 9.5 4.5-2-4-9H21z" fill={ENCRE} stroke="#fff" strokeWidth="2" strokeLinejoin="round" /></svg>
      </Pose>
      <Pose x={c[0]} y={c[1]} o={croix} e={taille} origine="0 0">
        <svg width="40" height="40" viewBox="0 0 40 40" style={{ position: "absolute", left: -20, top: -20 }}><path d="M20 3v34M3 20h34" stroke="#fff" strokeWidth="5" strokeLinecap="round" /><path d="M20 3v34M3 20h34" stroke={ENCRE} strokeWidth="2" strokeLinecap="round" /></svg>
      </Pose>
      {clics.map((a) => { const p = av(t, a, 0.4); return <Pose key={a} x={c[0] - 22} y={c[1] - 22} l={44} h={44} o={t < a ? 0 : 1 - p} e={m(0.3, 1.5, p) * taille} style={{ borderRadius: 22, border: `3px solid ${BLEU}`, boxSizing: "border-box" }} />; })}
    </>
  );
};

const Touches: React.FC<{ t: number }> = ({ t }) => {
  const f = av(t, 2.75, 0.3, depart);
  return (
    <Pose x={56} y={484} o={1 - f}>
      <div style={{ display: "flex", gap: 14, transform: `translateY(${-16 * f}px)` }}>
        {([["⇧", R.touche1], ["⌘", R.touche2], ["2", R.touche3]] as const).map(([x, a]) => {
          const p = av(t, a - 0.05, 0.09) * (1 - av(t, 2.5, 0.25));
          return (
            <span key={x} style={{ width: 88, height: 88, borderRadius: 22, display: "grid", placeItems: "center", fontSize: 39, fontWeight: 600, transform: `translateY(${7 * p}px) scale(${1 - 0.05 * p})`, color: p > 0.5 ? "#fff" : ENCRE, background: `rgba(${[247, 251, 252].map((v, i) => Math.round(m(v, [10, 95, 214][i], p))).join()},${m(0.82, 0.96, p)})`, boxShadow: `0 ${m(7, 1, p)}px 0 ${p > 0.5 ? "#0847a3" : "rgba(196,212,218,.95)"}, 0 ${m(24, 8, p)}px 34px -10px rgba(8,20,28,.45), inset 0 1.5px 0 rgba(255,255,255,.7)` }}>{x}</span>
          );
        })}
      </div>
    </Pose>
  );
};

const TITRES: [number, number, string][] = [
  [-1, 4.1, "Un raccourci."], [4.4, 8.4, "La zone qu’il faut."], [9.0, 13.5, "Rangée aussitôt."], [14.5, 18.4, "Fenêtre ou écran."],
  [20.6, 25.5, "Retrouvée par un mot."], [27.0, 31.4, "Son texte, à copier."], [33.2, 35.9, "Glissée où il faut."], [36.4, 40.9, "Même depuis l’iPhone."],
];

export const Film: React.FC = () => {
  const { fps } = useVideoConfig();
  const t = useCurrentFrame() / fps, k = camera(t);
  const ombre = TITRES.reduce((s, [a, b]) => Math.max(s, entre(t, a, b, 0.4, 0.4)), 0);
  return (
    <AbsoluteFill style={{ background: "#0a3142" }}>
      <div style={{ position: "absolute", width: 1280, height: 720, transform: "scale(1.5)", transformOrigin: "0 0", overflow: "hidden", fontFamily: "'Inter Variable', sans-serif", fontSize: 15, lineHeight: "20px", color: ENCRE }}>
        {t < R.logo + 0.9 && (
          <>
            <div style={{ position: "absolute", width: 1280, height: 720, transformOrigin: "0 0", transform: `translate(${640 - k.x * k.s}px, ${360 - k.y * k.s}px) scale(${k.s})` }}><Bureau t={t} e={k.s} /></div>
            <Pose l={1280} h={720} o={ombre} style={{ backgroundImage: "radial-gradient(ellipse 62% 50% at 0% 100%, rgba(4,24,34,.78), rgba(4,24,34,.55) 45%, rgba(4,24,34,0))" }} />
            <Touches t={t} />
            {TITRES.map(([a, b, x]) => <Titre key={x} t={t} a={a} b={b} texte={x} />)}
          </>
        )}
        <Logo t={t} a={R.logo} x={640 + (1060 - k.x) * k.s} y={360 + (656 - k.y) * k.s} e={k.s} />
      </div>
      <Audio src={staticFile("sons/bande.wav")} />
    </AbsoluteFill>
  );
};
