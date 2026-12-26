// Écrit une image de 800 × 600 qui contient le texte donné. Usage : texte <fichier> <texte>
import AppKit

let image = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: 800, pixelsHigh: 600, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: 800, height: 600).fill()
(CommandLine.arguments[2] as NSString).draw(at: NSPoint(x: 80, y: 280), withAttributes: [
    .font: NSFont.systemFont(ofSize: 56), .foregroundColor: NSColor.black,
])
try! image.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
