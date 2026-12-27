"""Bande-son : chaque bruitage est calé sur son repère (src/reperes.json), à l'échantillon près."""
import json, subprocess, wave
import numpy as np

F, DUREE = 48000, 45
GAIN = 8.5
R = json.load(open("src/reperes.json"))
rng = np.random.default_rng(94)
piste = np.zeros((F * DUREE, 2))


def lire(nom, hauteur=1.0):
    filtre = f"asetrate={int(44100 * hauteur)},aresample={F}"
    brut = subprocess.run(["ffmpeg", "-v", "error", "-i", f"public/sons/{nom}.mp3", "-ar", "44100", "-af", filtre, "-ac", "1", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(brut, np.float32).astype(float)


def attaque(s):
    """Début audible : première fenêtre de 5 ms à moins de 20 dB du maximum."""
    n = F // 200
    e = np.abs(s[: len(s) // n * n]).reshape(-1, n).max(1)
    return int(np.argmax(e > e.max() / 10)) * n


def grave(s, coupe):
    f = np.fft.rfft(s, len(s) + F)
    k = np.fft.rfftfreq(len(s) + F, 1 / F)
    return np.fft.irfft(f / np.sqrt(1 + (k / coupe) ** 4))[: len(s)]


def poser(s, t, niveau, cote=0.0, sommet=False, coupe=None):
    """`niveau` en dB, `cote` de -1 (gauche) à 1 (droite). `sommet` cale le point le plus fort."""
    if coupe:
        s = grave(s, coupe)
    s = s / np.abs(s).max() * 10 ** (niveau / 20)
    ref = int(np.argmax(np.convolve(np.abs(s), np.ones(960) / 960, "same"))) if sommet else attaque(s)
    d = round(t * F) - ref
    if d < 0:
        s, d = s[-d:], 0
    s = s[: len(piste) - d]
    piste[d : d + len(s), 0] += s * np.sqrt((1 - cote) / 2) * 1.414
    piste[d : d + len(s), 1] += s * np.sqrt((1 + cote) / 2) * 1.414


def note(freq, duree, attaque_s=0.004, chute=5.0):
    x = np.arange(int(duree * F)) / F
    s = sum(a * np.sin(2 * np.pi * freq * k * x) * np.exp(-chute * c * x) for k, a, c in ((1, 1, 1), (2, 0.28, 1.7), (3.01, 0.1, 3), (4, 0.05, 4)))
    return s * np.minimum(1, x / attaque_s) * np.minimum(1, (duree - x) / 0.05)


def goutte(haut):
    """Son bref dont la hauteur monte, comme une goutte."""
    x = np.arange(int(0.28 * F)) / F
    f = haut * (0.55 + 0.45 * (1 - np.exp(-x * 38)))
    return np.sin(2 * np.pi * np.cumsum(f) / F) * np.exp(-17 * x) * np.minimum(1, x / 0.003)


# Le raccourci : trois touches sèches, de hauteurs voisines.
for t, h, c in ((R["touche1"], 0.94, -0.35), (R["touche2"], 1.0, -0.3), (R["touche3"], 1.07, -0.25)):
    poser(lire("key-press", h), t, -11, c)
# La zone, le déclic, la carte et la capsule.
souffle = lambda t, n, c=0.0: poser(lire("whoosh-short", 0.7), t, n, c, sommet=True, coupe=1700)
souffle(4.0, -21)
poser(lire("click", 0.86), R["traceFin"] + 0.3, -9)
poser(lire("click", 1.25), R["traceFin"] + 0.37, -15)
souffle(8.8, -20, 0.2)
poser(goutte(720), R["capsule1"], -12, 0.4)
# Les deux options : deux notes brèves.
poser(note(587.33, 0.7, chute=7), R["fenetre"] - 0.05, -17, 0.2)
poser(note(880.00, 0.8, chute=7), R["fenetre"] + 0.09, -18, 0.25)
# La recherche : clics, frappe, puis l'accent quand l'image est trouvée.
poser(lire("click"), R["ouvrir"] - 0.08, -16, 0.4)
poser(lire("click", 1.05), R["champ"], -18, 0.3)
for t in R["lettres"]:
    poser(lire("key-press", rng.uniform(0.98, 1.12)), t, -13.5 + rng.uniform(-1, 1), 0.2)
poser(note(1174.66, 1.0, chute=5), R["trouvee"] + 0.55, -16, 0.1)
# L'aperçu et la copie du texte.
poser(lire("click", 0.97), R["apercu"] - 0.08, -17, 0.1)
souffle(R["apercu"] + 0.18, -23)
poser(lire("click", 1.05), R["copier"], -15, 0.1)
# Le glisser : un souffle, puis un contact mat.
souffle(33.45, -21, -0.1)
poser(lire("pop", 0.62), R["depose"], -13, -0.3, coupe=900)
# L'iPhone : toucher, vol, arrivée, capsule.
souffle(R["telephone"] + 0.15, -23, 0.1)
poser(lire("click", 1.18), R["envoi"], -15, 0.1)
souffle(R["envoi"] + 0.55, -19, 0.25)
poser(note(880.00, 0.8, chute=7), R["recue"] + 0.1, -18, 0.3)
poser(goutte(820), R["capsule2"], -12, 0.4)
# Le logo : accord de ré, déployé.
souffle(R["logo"] + 0.35, -17)
for i, (f, g) in enumerate(((146.83, -16), (220.00, -18), (293.66, -18), (369.99, -20), (440.00, -21), (659.26, -24))):
    poser(note(f, 3.2, attaque_s=0.006, chute=1.5), R["accord"] + i * 0.035, g, (-1) ** i * 0.12 * i / 2)

# Une petite pièce commune à tous les sons.
x = np.arange(int(1.1 * F)) / F
for c in (0, 1):
    salle = grave(rng.standard_normal(len(x)) * np.exp(-6.5 * x), 3500)
    salle /= np.sqrt((salle**2).sum())
    n = len(piste) + len(x)
    piste[:, c] += 0.16 * np.fft.irfft(np.fft.rfft(piste[:, c], n) * np.fft.rfft(salle, n), n)[: len(piste)]
piste *= np.minimum(1, (DUREE - np.arange(len(piste)) / F) / 0.4)[:, None]

# La musique s'efface un peu sous chaque bruitage, puis revient en un quart de seconde.
musique = np.load("public/sons/musique.npy").astype(float)
n = F // 100
force = np.sqrt((piste**2).mean(1).reshape(-1, n).mean(1))
suivi, v = [], 0.0
for e in force:
    v = max(e, v * 0.96)
    suivi.append(v)
creux = 1 / (1 + (np.array(suivi) / 0.012) ** 1.2 * 0.45).clip(1, 2)
creux = np.interp(np.arange(len(piste)), np.arange(len(creux)) * n, creux)
bruitages, lit = piste.copy(), 0.8 * musique * creux[:, None]
piste += lit
with wave.open("public/sons/brut.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(F)
    w.writeframes((piste * 32767).astype("<i2").tobytes())

# Niveau final : gain, puis limiteur qui laisse 1,5 dB de marge.
filtre = f"volume={GAIN}dB,aresample=192000,alimiter=limit=0.8:attack=1:release=60:level=0,aresample={F}"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "public/sons/brut.wav", "-af", filtre, "-c:a", "pcm_s16le", "public/sons/bande.wav"], check=True)
