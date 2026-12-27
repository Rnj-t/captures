"""Musique originale du film, écrite sur la grille des actions puis jouée par FluidSynth.

La mesure 0 tombe sur l'accord final. À ce tempo, la capsule (-15), le bouton + (-14)
et l'iPhone (-3) tombent aussi sur un début de mesure.
"""
import json, os, struct, subprocess, tempfile
import numpy as np

F, DUREE, TEMPO = 48000, 45, 125.25
BANQUE = os.environ.get("BANQUE", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
R = json.load(open("src/reperes.json"))
N = 60 / TEMPO
rng = np.random.default_rng(941)
instant = lambda mesure, noire=0.0: R["accord"] + (mesure * 4 + noire) * N

# Un accord par mesure : basse, puis voix. Ré, si mineur, sol, la suspendu.
ACCORDS = [(38, (57, 62, 64, 66)), (35, (57, 62, 64, 66)), (43, (59, 62, 64, 69)), (33, (57, 59, 62, 64))]
accord = lambda k: ACCORDS[k % 4]


def jouer(programme, notes, percussion=False):
    """notes : (début en s, durée en s, hauteur, force). Rend le son, calé à l'échantillon près."""
    canal, ev = (9 if percussion else 0), []
    for t, d, h, v in notes:
        t = max(0, t + (0 if percussion else rng.normal(0, 0.004)))
        ev += [(t, 1, h, int(np.clip(v + rng.normal(0, 3), 1, 127))), (min(t + d, DUREE), 0, h, 0)]
    ev.sort(key=lambda e: (round(e[0] * 1000), e[1]))

    def var(n):
        o = [n & 127]
        while n := n >> 7:
            o.insert(0, n & 127 | 128)
        return bytes(o)

    # Un battement par seconde et 1000 divisions : une unité vaut une milliseconde.
    piste, avant = b"\x00\xff\x51\x03" + (1_000_000).to_bytes(3, "big") + bytes([0, 0xC0 | canal, programme]), 0
    for t, marche, h, v in ev:
        ms = round(t * 1000)
        piste += var(ms - avant) + bytes([(0x90 if marche else 0x80) | canal, h, v])
        avant = ms
    piste += b"\x00\xff\x2f\x00"
    with tempfile.TemporaryDirectory() as dossier:
        midi, brut = f"{dossier}/p.mid", f"{dossier}/p.raw"
        open(midi, "wb").write(b"MThd" + struct.pack(">IHHH", 6, 0, 1, 1000) + b"MTrk" + struct.pack(">I", len(piste)) + piste)
        subprocess.run(["fluidsynth", "-niq", "-g", "0.4", "-r", str(F), "-o", "synth.chorus.active=0", "-o", "synth.reverb.room-size=0.6",
                        "-o", "synth.reverb.level=0.5", "-O", "float", "-T", "raw", "-F", brut, BANQUE, midi], check=True, capture_output=True)
        s = np.fromfile(brut, "<f4").reshape(-1, 2).astype(float)
    s = s[: F * DUREE]
    return np.pad(s, ((0, F * DUREE - len(s)), (0, 0)))


def filtre(s, bas=None, haut=None, eclat=0):
    f = np.fft.rfft(s, axis=0)
    k = np.fft.rfftfreq(len(s), 1 / F)[:, None]
    if bas:
        f *= (k / bas) ** 2 / np.sqrt(1 + (k / bas) ** 4)
    if haut:
        f /= np.sqrt(1 + (k / haut) ** 4)
    if eclat:  # Relève les aigus au-dessus de 1,8 kHz, en dB.
        f *= 1 + (10 ** (eclat / 20) - 1) / (1 + (1800 / np.maximum(k, 1)) ** 2)
    return np.fft.irfft(f, len(s), axis=0)


def niveau(s, db, cote=0.0):
    """Niveau moyen des passages joués, puis place dans l'espace."""
    e = np.sqrt((s**2).reshape(-1, F // 10, 2).mean((1, 2)))
    s = s * 10 ** (db / 20) / np.sqrt((e[e > e.max() / 20] ** 2).mean())
    return s * np.array([np.sqrt(1 - cote), np.sqrt(1 + cote)])


def composer():
    nappe, perles, basse, piano, chant, tempo_, grave = [], [], [], [], [], [], []
    for k in range(-22, 0):
        fond, voix = accord(k)
        t, plein = instant(k), k in range(-14, -12) or k in range(-8, 0)
        fin = 3 if k == -1 else 4  # Tout se tait sur la dernière capsule, avant l'accord.
        nappe += [(t, fin * N * 0.97, h, 62) for h in voix[:3]]
        # Arpège en croches, plus léger au début et pendant la recherche.
        for i, p in enumerate((0, 2, 1, 3, 2, 1, 3, 2)):
            if i / 2 < fin and k >= -21 and (k >= -18 or i % 2 == 0):
                perles.append((t + i * N / 2, N * 0.9, voix[p] + 12, (82 if i % 4 == 0 else 62) - (10 if k < -18 or -12 <= k < -8 else 0)))
        if k >= -18 and not -12 <= k < -10:
            for b, d, h in ((0, 1.4, 0), (1.5, 0.9, 0), (2.5, 0.45, 12), (3, 0.9, 7)):
                if b < fin and (plein or b < 2):
                    basse.append((t + b * N, d * N, fond + h if fond + h < 52 else fond, 92 if b == 0 else 76))
        if plein:
            piano += [(t + b * N, 0.7 * N, h, v) for b, v in ((0, 74), (1.5, 58), (2.5, 62)) if b < fin for h in voix]
        # Battue : grosse caisse douce, bord de caisse, œuf.
        if k >= -18 and not -12 <= k < -9:
            grave += [t + b * N for b in ((0, 2, 2.5) if plein else (0, 2)) if b < fin]
            tempo_ += [(t + b * N, 0.2, 37, 58 if plein else 42) for b in (1, 3) if b < fin]
        if k >= -15:
            tempo_ += [(t + i * N / 2, 0.1, 70, 66 if i % 2 else 40) for i in range(2 * fin)]
    # Mélodie : un motif, repris plus haut à l'arrivée de l'iPhone.
    motif = {2: ((0, 1.5, 74), (1.5, 1, 78), (2.5, 1.5, 81)), 3: ((0, 1.5, 76), (1.5, 2.5, 74)),
             0: ((0, 1.5, 78), (1.5, 1, 76), (2.5, 1.5, 74)), 1: ((0, 1, 69), (1, 3, 74))}
    for k in (-14, -13, -8, -7, -6, -5, -4, -3, -2):
        for b, d, h in motif[k % 4]:
            chant.append((instant(k, b), d * N, h + (12 if k == -3 else 0), 78))
    # Montée puis accord final.
    chant += [(instant(-1, b), N * 0.5, h, 66 + 6 * i) for i, (b, h) in enumerate(((0, 69), (0.5, 71), (1, 74), (1.5, 76), (2, 78), (2.5, 81)))]
    fin_accord = [(instant(0), 3.0, h, 78) for h in (50, 57, 62, 66, 69, 76)]
    piano += fin_accord
    nappe += [(t, 2.6, h, 60) for t, _, h, _ in fin_accord[1:4]]
    basse.append((instant(0), 2.6, 38, 90))
    perles += [(instant(0, i / 2), 1.2, h, 70 - 6 * i) for i, h in enumerate((74, 81, 86, 88))]
    grave.append(instant(0))

    # Grosse caisse : une sinusoïde qui descend, sans attaque sèche.
    caisse, creux = np.zeros((F * DUREE, 2)), np.ones(F * DUREE)
    x = np.arange(int(0.32 * F)) / F
    coup = np.sin(2 * np.pi * (48 * x + 72 / 28 * (1 - np.exp(-28 * x)))) * np.exp(-11 * x) * np.minimum(1, x / 0.003)
    for t in grave:
        d = round(t * F)
        caisse[d : d + len(x)] += coup[: F * DUREE - d, None]
        creux[d : d + len(x)] = np.minimum(creux[d : d + len(x)], 1 - 0.32 * np.exp(-x / 0.09)[: F * DUREE - d])

    pistes = [
        niveau(filtre(jouer(89, nappe), 180, 5000, 4), -32),
        niveau(filtre(jouer(12, perles), 300, 14000, 9), -27, -0.25),
        niveau(filtre(jouer(33, basse), 35, 1800), -28),
        niveau(filtre(jouer(4, piano), 220, 12000, 9), -29.5, 0.2),
        niveau(filtre(jouer(11, chant), 350, 12000, 6), -28.5, 0.1),
    ]
    mixage = sum(pistes) * creux[:, None]
    mixage += niveau(filtre(jouer(0, tempo_, True), 400, 9000), -36, 0.3) + niveau(caisse, -27)
    t = np.arange(F * DUREE) / F
    mixage *= (np.minimum(1, t / 0.4) * np.clip((DUREE - 0.1 - t) / 1.6, 0, 1))[:, None]
    return mixage


if __name__ == "__main__":
    np.save("public/sons/musique.npy", composer().astype(np.float32))
