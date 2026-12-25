import AppKit
import SwiftUI

/// Surface posée sur une image : un clic l'ouvre, un glisser emporte le fichier.
/// AppKit dit quand le glisser se termine, et suit le pointeur même quand une autre app est active.
struct PoigneeImage: NSViewRepresentable {
    let url: URL
    /// Image qui suit le pointeur pendant le glisser.
    let apercu: CGImage?
    let nom: String
    let ouvrir: () -> Void
    var glisser: (Bool) -> Void = { _ in }
    var survoler: (Bool) -> Void = { _ in }
    /// Actions proposées par VoiceOver, en plus de l'ouverture.
    var actions: [(nom: String, faire: () -> Void)] = []

    func makeNSView(context: Context) -> VuePoignee { VuePoignee(self) }
    func updateNSView(_ vue: VuePoignee, context: Context) { vue.poignee = self }
}

final class VuePoignee: NSView, NSDraggingSource {
    var poignee: PoigneeImage { didSet { decrire() } }
    private var depart: NSPoint?
    private var aire: NSTrackingArea?

    init(_ poignee: PoigneeImage) {
        self.poignee = poignee
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        decrire()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Vue créée par le code seulement") }

    private func decrire() {
        setAccessibilityLabel(poignee.nom)
        setAccessibilityCustomActions(poignee.actions.map { action in
            NSAccessibilityCustomAction(name: action.nom) {
                action.faire()
                return true
            }
        })
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool {
        poignee.ouvrir()
        return true
    }

    // MARK: Survol

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let aire { removeTrackingArea(aire) }
        let nouvelle = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
        )
        addTrackingArea(nouvelle)
        aire = nouvelle
    }

    override func mouseEntered(with event: NSEvent) { poignee.survoler(true) }
    override func mouseExited(with event: NSEvent) { poignee.survoler(false) }

    // MARK: Clic et glisser

    override func mouseDown(with event: NSEvent) { depart = event.locationInWindow }

    override func mouseUp(with event: NSEvent) {
        guard depart != nil else { return }
        depart = nil
        if bounds.contains(convert(event.locationInWindow, from: nil)) { poignee.ouvrir() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let image = poignee.apercu, let depart,
              hypot(event.locationInWindow.x - depart.x, event.locationInWindow.y - depart.y) > 4 else { return }
        self.depart = nil
        let objet = NSDraggingItem(pasteboardWriter: poignee.url as NSURL)
        // Une petite image suit le pointeur, sans cacher l'endroit où la déposer.
        let echelle = 120 / CGFloat(max(image.width, image.height))
        let taille = NSSize(width: CGFloat(image.width) * echelle, height: CGFloat(image.height) * echelle)
        let souris = convert(event.locationInWindow, from: nil)
        objet.setDraggingFrame(
            NSRect(x: souris.x - taille.width / 2, y: souris.y - taille.height / 2, width: taille.width, height: taille.height),
            contents: NSImage(cgImage: image, size: taille)
        )
        poignee.glisser(true)
        beginDraggingSession(with: [objet], event: event, source: self)
    }

    /// Copie seulement : la capture reste dans son dossier.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor contexte: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        poignee.glisser(false)
    }
}
