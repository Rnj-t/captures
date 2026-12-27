import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Surface posée sur une image : un clic l'ouvre, un glisser emporte le fichier, et ceux de la sélection s'il en fait partie.
/// AppKit dit quand le glisser se termine, et suit le pointeur même quand une autre app est active.
struct PoigneeImage: NSViewRepresentable {
    let url: URL
    /// Image qui suit le pointeur pendant le glisser.
    let apercu: CGImage?
    let nom: String
    let ouvrir: () -> Void
    /// Autres captures emportées avec celle-ci, avec leur vignette si elle est en mémoire. Demandées au début du glisser.
    var compagnes: () -> [(url: URL, image: CGImage?)] = { [] }
    var glisser: (Bool) -> Void = { _ in }
    /// Une autre app a accepté ce nombre de captures.
    var deposer: (Int) -> Void = { _ in }
    var survoler: (Bool) -> Void = { _ in }
    /// Actions proposées par VoiceOver, en plus de l'ouverture.
    var actions: [(nom: String, faire: () -> Void)] = []

    func makeNSView(context: Context) -> VuePoignee { VuePoignee(self) }
    func updateNSView(_ vue: VuePoignee, context: Context) { vue.poignee = self }
}

final class VuePoignee: NSView, NSDraggingSource {
    var poignee: PoigneeImage { didSet { decrire() } }
    private var depart: NSPoint?
    private var dessus = false
    private var emportees = 0

    init(_ poignee: PoigneeImage) {
        self.poignee = poignee
        super.init(frame: .zero)
        // Posée une seule fois : macOS l'ajuste à la partie visible. La recréer provoquerait de fausses sorties du pointeur.
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
        ))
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
        // Le défilement déplace l'image sous un pointeur immobile. Après la mise en page : SwiftUI refuse un changement pendant.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            signaler(estSousLePointeur)
        }
    }

    override func mouseEntered(with event: NSEvent) { signaler(true) }
    override func mouseExited(with event: NSEvent) { signaler(false) }

    private func signaler(_ nouveau: Bool) {
        guard nouveau != dessus else { return }
        dessus = nouveau
        poignee.survoler(nouveau)
    }

    /// Faux si une autre fenêtre recouvre l'image à cet endroit.
    private var estSousLePointeur: Bool {
        guard let window, window.isVisible,
              visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return false }
        return NSWindow.windowNumber(at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0) == window.windowNumber
    }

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
        let souris = convert(event.locationInWindow, from: nil)
        let objets = [objet(poignee.url, image, souris)] + poignee.compagnes().map { objet($0.url, $0.image, souris) }
        emportees = objets.count
        poignee.glisser(true)
        let session = beginDraggingSession(with: objets, event: event, source: self)
        // Plusieurs captures se rassemblent sous le pointeur, avec leur nombre.
        if objets.count > 1 { session.draggingFormation = .pile }
    }

    /// Une petite image suit le pointeur, sans cacher l'endroit où la déposer.
    private func objet(_ url: URL, _ image: CGImage?, _ souris: NSPoint) -> NSDraggingItem {
        let objet = NSDraggingItem(pasteboardWriter: url as NSURL)
        guard let image else {
            // Vignette sortie de la mémoire : l'icône des images la remplace.
            objet.setDraggingFrame(
                NSRect(x: souris.x - 32, y: souris.y - 32, width: 64, height: 64), contents: NSWorkspace.shared.icon(for: .image)
            )
            return objet
        }
        let echelle = 120 / CGFloat(max(image.width, image.height))
        let taille = NSSize(width: CGFloat(image.width) * echelle, height: CGFloat(image.height) * echelle)
        objet.setDraggingFrame(
            NSRect(x: souris.x - taille.width / 2, y: souris.y - taille.height / 2, width: taille.width, height: taille.height),
            contents: NSImage(cgImage: image, size: taille)
        )
        return objet
    }

    /// Copie seulement : la capture reste dans son dossier.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor contexte: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        poignee.glisser(false)
        if operation != [] { poignee.deposer(emportees) }
    }
}
