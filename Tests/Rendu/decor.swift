// Fenêtre active très contrastée, placée sous la capsule pour juger le verre.
import AppKit

final class Rayures: NSView {
    override func draw(_ zone: NSRect) {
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
