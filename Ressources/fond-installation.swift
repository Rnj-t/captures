// Dessine le fond de la fenêtre d'installation, en simple et en double densité. Usage : fond-installation <dossier>
// Les icônes et leurs noms sont posés par le Finder : leurs places sont dans scripts/image-disque.sh.
import AppKit

let taille = NSSize(width: 640, height: 500)
let encre = NSColor(srgbRed: 0x11 / 255, green: 0x19 / 255, blue: 0x1E / 255, alpha: 1)
let discrete = NSColor(srgbRed: 0x33 / 255, green: 0x41 / 255, blue: 0x4A / 255, alpha: 1)

/// L'axe vertical part du haut, comme dans le Finder.
func ecrire(_ texte: String, _ corps: CGFloat, _ graisse: NSFont.Weight, _ couleur: NSColor, _ cadre: NSRect, _ alignement: NSTextAlignment) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignement
    style.lineSpacing = 3
    (texte as NSString).draw(with: cadre, options: .usesLineFragmentOrigin, attributes: [
        .font: NSFont.systemFont(ofSize: corps, weight: graisse), .foregroundColor: couleur, .paragraphStyle: style,
    ])
}

func dessiner() {
    NSGradient(starting: NSColor(srgbRed: 0.95, green: 0.98, blue: 0.99, alpha: 1), ending: NSColor(srgbRed: 0.84, green: 0.92, blue: 0.95, alpha: 1))!
        .draw(in: NSRect(origin: .zero, size: taille), angle: 90)

    // De Captures vers Applications.
    let fleche = NSBezierPath()
    fleche.move(to: NSPoint(x: 282, y: 110)); fleche.line(to: NSPoint(x: 358, y: 110))
    fleche.move(to: NSPoint(x: 345, y: 97)); fleche.line(to: NSPoint(x: 358, y: 110)); fleche.line(to: NSPoint(x: 345, y: 123))
    fleche.lineWidth = 4
    fleche.lineCapStyle = .round
    fleche.lineJoinStyle = .round
    NSColor(srgbRed: 0x13 / 255, green: 0x4F / 255, blue: 0x61 / 255, alpha: 1).setStroke()
    fleche.stroke()

    ecrire("Glissez Captures dans Applications", 24, .semibold, encre, NSRect(x: 40, y: 214, width: 560, height: 32), .center)
    ecrire(
        "À la première ouverture, macOS bloque l'app. Pour l'autoriser :\nRéglages Système > Confidentialité et sécurité > « Ouvrir quand même ».",
        14, .regular, discrete, NSRect(x: 40, y: 254, width: 560, height: 48), .center
    )

    NSColor(srgbRed: 18 / 255, green: 38 / 255, blue: 48 / 255, alpha: 0.07).setFill()
    NSBezierPath(roundedRect: NSRect(x: 20, y: 326, width: 600, height: 154), xRadius: 20, yRadius: 20).fill()
    ecrire("App déjà jetée à la corbeille ?", 15, .semibold, encre, NSRect(x: 200, y: 366, width: 396, height: 22), .left)
    ecrire(
        "Si vous l'avez jetée sans passer par ses réglages, ouvrez ce désinstalleur : il retire ce qui est resté.",
        14, .regular, discrete, NSRect(x: 200, y: 390, width: 396, height: 48), .left
    )
}

let dossier = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
for densite in [1, 2] {
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(taille.width) * densite, pixelsHigh: Int(taille.height) * densite, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    image.size = taille
    let contexte = NSGraphicsContext(bitmapImageRep: image)!
    let retournement = NSAffineTransform()
    retournement.translateX(by: 0, yBy: taille.height)
    retournement.scaleX(by: 1, yBy: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: contexte.cgContext, flipped: true)
    retournement.concat()
    dessiner()
    contexte.flushGraphics()
    try image.representation(using: .png, properties: [:])!.write(to: dossier.appending(path: "fond\(densite == 2 ? "@2x" : "").png"))
}
