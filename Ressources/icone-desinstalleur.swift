// Dessine l'icône du désinstalleur, et copie en image celle de l'app. Usage : icone-desinstalleur <app> <dossier>
import AppKit

let app = CommandLine.arguments[1], dossier = URL(filePath: CommandLine.arguments[2], directoryHint: .isDirectory)

func ecrire(_ cote: Int, _ url: URL, _ dessiner: (CGFloat) -> Void) throws {
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: cote, pixelsHigh: cote, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    dessiner(CGFloat(cote))
    NSGraphicsContext.current?.flushGraphics()
    try image.representation(using: .png, properties: [:])!.write(to: url)
}

/// Une corbeille blanche sur fond gris, comme dans la maquette.
func corbeille(_ cote: CGFloat) {
    let fond = cote * 824 / 1024, marge = (cote - fond) / 2
    NSColor(srgbRed: 0x5D / 255, green: 0x6B / 255, blue: 0x73 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: marge, y: marge, width: fond, height: fond), xRadius: fond / 4, yRadius: fond / 4).fill()
    // Tracé sur une grille de 24, dont l'axe vertical descend.
    let pas = fond * 0.55 / 24, bord = (cote - 24 * pas) / 2
    func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: bord + x * pas, y: cote - bord - y * pas) }
    let trait = NSBezierPath()
    for ligne in [[(5, 7), (19, 7)], [(10, 7), (10, 4.5), (14, 4.5), (14, 7)], [(7, 7), (7.8, 19.5), (16.2, 19.5), (17, 7)]] as [[(CGFloat, CGFloat)]] {
        trait.move(to: point(ligne[0].0, ligne[0].1))
        for p in ligne.dropFirst() { trait.line(to: point(p.0, p.1)) }
    }
    trait.lineWidth = 1.8 * pas
    trait.lineCapStyle = .round
    trait.lineJoinStyle = .round
    NSColor.white.setStroke()
    trait.stroke()
}

let icones = dossier.appending(path: "Icone.iconset", directoryHint: .isDirectory)
try? FileManager.default.removeItem(at: icones)
try FileManager.default.createDirectory(at: icones, withIntermediateDirectories: true)
for cote in [16, 32, 128, 256, 512] {
    try ecrire(cote, icones.appending(path: "icon_\(cote)x\(cote).png"), corbeille)
    try ecrire(cote * 2, icones.appending(path: "icon_\(cote)x\(cote)@2x.png"), corbeille)
}
let source = NSWorkspace.shared.icon(forFile: app)
try ecrire(256, dossier.appending(path: "Captures.png")) { source.draw(in: NSRect(x: 0, y: 0, width: $0, height: $0)) }
