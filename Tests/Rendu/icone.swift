// Relit des couleurs dans une icône. Usage : icone <app|image.png> <sortie.png> <clair|sombre>
import AppKit

let arguments = CommandLine.arguments
let entree = arguments[1], sombre = arguments[3] == "sombre"
let source = entree.hasSuffix(".app") ? NSWorkspace.shared.icon(forFile: entree) : NSImage(contentsOfFile: entree)!
let taille = 512
let dessin = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: taille, pixelsHigh: taille, bitsPerSample: 8, samplesPerPixel: 4,
                              hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: dessin)
source.draw(in: NSRect(x: 0, y: 0, width: taille, height: taille))
NSGraphicsContext.current?.flushGraphics()
try! dessin.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[2]))

// Le fond peut avoir une marge transparente : les positions sont relatives à la forme visible.
func alpha(_ x: Int, _ y: Int) -> CGFloat { dessin.colorAt(x: x, y: y)!.alphaComponent }
let colonnes = (0..<taille).filter { alpha($0, taille / 2) > 0.95 }, lignes = (0..<taille).filter { alpha(taille / 2, $0) > 0.95 }
guard let gauche = colonnes.first, let droite = colonnes.last, let haut = lignes.first, let bas = lignes.last else { print("Icône vide"); exit(1) }
func couleur(_ x: Double, _ y: Double) -> (r: Double, v: Double, b: Double) {
    let c = dessin.colorAt(x: gauche + Int(x / 1024 * Double(droite - gauche)), y: haut + Int(y / 1024 * Double(bas - haut)))!
    return (c.redComponent, c.greenComponent, c.blueComponent)
}
let fond = couleur(512, 230), viseur = couleur(168, 300), soleil = couleur(585, 446)
for (nom, c) in [("fond", fond), ("viseur", viseur), ("soleil", soleil)] { print(String(format: "%@ : %.2f %.2f %.2f", nom, c.r, c.v, c.b)) }
let juste = soleil.r > 0.8 && soleil.b < 0.5
    && (sombre ? fond.b < 0.45 && viseur.b > 0.75 && viseur.r < 0.7 : fond.b > 0.75 && fond.r < 0.5 && viseur.r > 0.8)
print(juste ? "Icône : conforme" : "Icône : couleurs inattendues")
exit(juste ? 0 : 1)
