// Fenêtre placée sous la capsule pour juger le verre : rayures, ou image donnée en argument.
// Elle affiche le nom des fichiers qu'on y dépose.
import AppKit

final class Rayures: NSView {
    let image = CommandLine.arguments.dropFirst().first.flatMap(NSImage.init(contentsOfFile:))

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("Non utilisé") }

    override func draggingEntered(_ glisser: any NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ glisser: any NSDraggingInfo) -> Bool {
        guard let url = NSURL(from: glisser.draggingPasteboard) as URL? else { return false }
        print("Déposé : \(url.lastPathComponent)")
        fflush(stdout)
        return true
    }

    override func draw(_ zone: NSRect) {
        if let image { return image.draw(in: bounds) }
        let couleurs: [NSColor] = [.systemRed, .white, .systemBlue, .systemYellow, .black, .systemGreen]
        for rang in 0...Int(bounds.width / 24) {
            couleurs[rang % couleurs.count].setFill()
            NSRect(x: CGFloat(rang) * 24, y: 0, width: 24, height: bounds.height).fill()
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let fenetre = NSWindow(
    contentRect: NSScreen.main!.visibleFrame, styleMask: [.titled, .closable], backing: .buffered, defer: false
)
fenetre.title = "Décor"
fenetre.contentView = Rayures()
fenetre.makeKeyAndOrderFront(nil)
app.activate()
app.run()
