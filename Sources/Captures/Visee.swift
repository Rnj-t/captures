import AppKit
import CapturesCoeur
import SwiftUI

/// Mode visée : un voile sur chaque écran, où l'on trace une zone ou choisit une fenêtre.
@MainActor
final class Visee {
    enum Choix { case zone(NSRect, NSScreen), ecran(NSScreen), fenetre(CGWindowID) }

    enum Mode {
        case fenetre, zone

        var consigne: String {
            switch self {
            case .fenetre: "Cliquez sur la fenêtre à capturer"
            case .zone: "Tracez une zone, ou cliquez pour tout l'écran"
            }
        }
    }

    private var voiles: [PanneauVisee] = []
    private var consigne: PanneauVerre?
    private var fin: ((Choix?) -> Void)?
    var estActive: Bool { fin != nil }

    /// `fin` reçoit `nil` si l'utilisateur abandonne.
    func commencer(_ mode: Mode, fin: @escaping (Choix?) -> Void) {
        self.fin = fin
        let souris = NSEvent.mouseLocation
        let actif = NSScreen.screens.first { NSMouseInRect(souris, $0.frame, false) } ?? NSScreen.main
        for ecran in NSScreen.screens {
            let voile = PanneauVisee(ecran: ecran, mode: mode) { [weak self] choix in self?.terminer(choix) }
            voiles.append(voile)
            voile.orderFrontRegardless()
            if ecran == actif { voile.makeKey() }
        }
        if let actif { montrerConsigne(mode.consigne, sur: actif) }
    }

    func abandonner() { terminer(nil) }

    private func terminer(_ choix: Choix?) {
        guard let fin else { return }
        self.fin = nil
        voiles.forEach { $0.close() }
        voiles = []
        consigne?.close()
        consigne = nil
        fin(choix)
    }

    private func montrerConsigne(_ texte: String, sur ecran: NSScreen) {
        let vue = ConsigneVue(texte: texte) { [weak self] in self?.abandonner() }
        let taille = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 700, height: 200))
        let panneau = PanneauVerre(contenu: vue)
        panneau.level = NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 1)
        panneau.setFrame(NSRect(
            x: (ecran.visibleFrame.midX - taille.width / 2).rounded(), y: ecran.visibleFrame.maxY - taille.height,
            width: taille.width, height: taille.height
        ), display: true)
        panneau.orderFrontRegardless()
        consigne = panneau
    }
}

private struct ConsigneVue: View {
    let texte: String
    let annuler: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(texte)
                .font(.system(size: 14))
            Button("Annuler", action: annuler)
                .font(.system(size: 14, weight: .semibold))
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .fixedSize()
        .padding(.leading, 20)
        .padding([.trailing, .vertical], 8)
        .glassEffect(.regular, in: .capsule)
        .padding(Mesures.ombre)
    }
}

/// Voile d'un écran. Il reçoit le clavier, pour Échap, sans activer l'app.
private final class PanneauVisee: NSPanel {
    init(ecran: NSScreen, mode: Visee.Mode, fin: @escaping (Visee.Choix?) -> Void) {
        super.init(
            contentRect: ecran.frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let vue = VueVisee(ecran: ecran, mode: mode, fin: fin)
        contentView = vue
        setFrame(ecran.frame, display: true)
        makeFirstResponder(vue)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    /// Sans cela, macOS pourrait décaler le voile sous la barre des menus.
    override func constrainFrameRect(_ cadre: NSRect, to ecran: NSScreen?) -> NSRect { cadre }
}

private final class VueVisee: NSView {
    private let ecran: NSScreen
    private let mode: Visee.Mode
    private let fin: (Visee.Choix?) -> Void
    private var depart: NSPoint?
    private var arrivee: NSPoint?
    /// Fenêtre sous le pointeur, dans le mode « Fenêtre ».
    private var fenetre: Fenetre?

    init(ecran: NSScreen, mode: Visee.Mode, fin: @escaping (Visee.Choix?) -> Void) {
        self.ecran = ecran
        self.mode = mode
        self.fin = fin
        super.init(frame: NSRect(origin: .zero, size: ecran.frame.size))
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.activeAlways, .cursorUpdate, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect], owner: self
        ))
        setAccessibilityLabel("Partie de l'écran à capturer")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Vue créée par le code seulement") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func cursorUpdate(with event: NSEvent) { montrerPointeur() }

    override func mouseMoved(with event: NSEvent) {
        montrerPointeur()
        survoler()
    }

    override func mouseExited(with event: NSEvent) {
        fenetre = nil
        needsDisplay = true
    }

    private func montrerPointeur() { (mode == .zone ? NSCursor.crosshair : .pointingHand).set() }

    /// Retient ce qui est sous le pointeur. La liste est relue à chaque fois : une fenêtre peut bouger ou se fermer.
    private func survoler() {
        guard mode == .fenetre else { return }
        let souris = NSEvent.mouseLocation
        let trouvee = NSMouseInRect(souris, ecran.frame, false) ? Fenetre.sous(souris, parmi: Self.fenetres()) : nil
        guard fenetre != trouvee else { return }
        fenetre = trouvee
        needsDisplay = true
    }

    private static func fenetres() -> [Fenetre] {
        let liste = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        return Fenetre.lire(
            liste as? [[String: Any]] ?? [], sauf: ProcessInfo.processInfo.processIdentifier,
            hauteur: NSScreen.screens.first?.frame.maxY ?? 0
        )
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { fin(nil) } // Échap
    }

    override func mouseDown(with event: NSEvent) {
        depart = convert(event.locationInWindow, from: nil)
        arrivee = depart
    }

    override func mouseDragged(with event: NSEvent) {
        guard mode == .zone else { return survoler() }
        arrivee = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard depart != nil else { return }
        switch mode {
        case .zone:
            arrivee = convert(event.locationInWindow, from: nil)
            if let zone {
                fin(.zone(zone.offsetBy(dx: ecran.frame.minX, dy: ecran.frame.minY), ecran))
            } else {
                fin(.ecran(ecran))
            }
        case .fenetre:
            depart = nil
            survoler()
            // Un clic à côté des fenêtres ne fait rien : la visée continue.
            if let fenetre { fin(.fenetre(fenetre.numero)) }
        }
    }

    private var zone: NSRect? {
        guard let depart, let arrivee else { return nil }
        return Zone.tracee(de: depart, a: arrivee, dans: bounds)
    }

    /// Partie laissée claire dans le voile : ce qui sera capturé.
    private var cible: NSRect? {
        switch mode {
        case .zone: return zone
        case .fenetre:
            guard let fenetre else { return nil }
            let visible = fenetre.cadre.offsetBy(dx: -ecran.frame.minX, dy: -ecran.frame.minY).intersection(bounds)
            return visible.isEmpty ? nil : visible
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let cible = cible
        let voile = NSBezierPath(rect: bounds)
        if let cible { voile.append(NSBezierPath(rect: cible)) }
        voile.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.32).setFill()
        voile.fill()
        guard let cible else { return }
        // Presque transparent : une zone tout à fait vide laisserait passer les clics.
        NSColor.black.withAlphaComponent(0.01).setFill()
        cible.fill()
        NSColor.white.setStroke()
        let bord = NSBezierPath(rect: cible.insetBy(dx: -0.75, dy: -0.75))
        bord.lineWidth = mode == .zone ? 1.5 : 3
        bord.stroke()
        if mode == .zone { dessinerDimensions(de: cible) }
    }

    private func dessinerDimensions(de zone: NSRect) {
        let texte = NSAttributedString(string: "\(Int(zone.width.rounded())) × \(Int(zone.height.rounded()))", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let taille = NSSize(width: texte.size().width + 18, height: 24)
        // Sous la zone, ou dedans si elle touche le bas de l'écran.
        let bas = zone.minY - taille.height - 8
        let etiquette = NSRect(
            x: min(max(8, zone.midX - taille.width / 2), bounds.maxX - taille.width - 8),
            y: bas >= 8 ? bas : zone.minY + 8, width: taille.width, height: taille.height
        )
        NSColor.black.withAlphaComponent(0.72).setFill()
        NSBezierPath(roundedRect: etiquette, xRadius: 12, yRadius: 12).fill()
        texte.draw(at: NSPoint(x: etiquette.minX + 9, y: etiquette.midY - texte.size().height / 2))
    }
}
