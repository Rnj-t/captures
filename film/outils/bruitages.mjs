// Récupère les bruitages Pixabay fournis avec HyperFrames, sans les ajouter au dépôt public.
import { execFileSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const VERSION = process.env.HYPERFRAMES ?? "0.10.75";
const NOMS = ["click", "key-press", "pop", "typing", "whoosh-short", "impact-bass-1"];
const tmp = mkdtempSync(join(tmpdir(), "bruitages-"));
const paquet = execFileSync("npm", ["pack", `hyperframes@${VERSION}`, "--silent", "--pack-destination", tmp]).toString().trim().split("\n").pop();
const dossier = "package/dist/skills/media-use/audio/assets/sfx";
execFileSync("tar", ["-xzf", join(tmp, paquet), "-C", tmp, dossier]);
mkdirSync("public/sons", { recursive: true });
for (const n of NOMS) cpSync(join(tmp, dossier, `${n}.mp3`), `public/sons/${n}.mp3`);
rmSync(tmp, { recursive: true });
