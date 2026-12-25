import AppKit
import CapturesCoeur
import SwiftUI

/// Mode visée : un voile sur chaque écran, où l'on trace une zone.
@MainActor
final class Visee {
    enum Choix { case zone(NSRect, NSScreen), ecran(NSScreen) }

    private var voiles: [PanneauVisee] = []
    private var consigne: PanneauVerre?
    private var fin: ((Choix?) -> Void)?
    var estActive: Bool { fin != nil }

    /// `fin` reçoit `nil` si l'utilisateur abandonne.
    func commencer(fin: @escaping (Choix?) -> Void) {
        self.fin = fin
        let souris = NSEvent.mouseLocation
        let actif = NSScreen.screens.first { NSMouseInRect(souris, $0.frame, false) } ?? NSScreen.main
        for ecran in NSScreen.screens {
            let voile = PanneauVisee(ecran: ecran) { [weak self] choix in self?.terminer(choix) }
            voiles.append(voile)
            voile.orderFrontRegardless()
            if ecran == actif { voile.makeKey() }
        }
        if let actif { montrerConsigne(sur: actif) }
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

    private func montrerConsigne(sur ecran: NSScreen) {
        let vue = ConsigneVue { [weak self] in self?.abandonner() }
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
    let annuler: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text("Tracez une zone, ou cliquez pour tout l'écran")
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
    init(ecran: NSScreen, fin: @escaping (Visee.Choix?) -> Void) {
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
        let vue = VueVisee(ecran: ecran, fin: fin)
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
    private let fin: (Visee.Choix?) -> Void
    private var depart: NSPoint?
    private var arrivee: NSPoint?

    init(ecran: NSScreen, fin: @escaping (Visee.Choix?) -> Void) {
        self.ecran = ecran
        self.fin = fin
        super.init(frame: NSRect(origin: .zero, size: ecran.frame.size))
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.activeAlways, .cursorUpdate, .mouseMoved, .inVisibleRect], owner: self
        ))
        setAccessibilityLabel("Zone à capturer")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Vue créée par le code seulement") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func cursorUpdate(with event: NSEvent) { NSCursor.crosshair.set() }
    override func mouseMoved(with event: NSEvent) { NSCursor.crosshair.set() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { fin(nil) } // Échap
    }

    override func mouseDown(with event: NSEvent) {
        depart = convert(event.locationInWindow, from: nil)
        arrivee = depart
    }

    override func mouseDragged(with event: NSEvent) {
        arrivee = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard depart != nil else { return }
        arrivee = convert(event.locationInWindow, from: nil)
        if let zone {
            fin(.zone(zone.offsetBy(dx: ecran.frame.minX, dy: ecran.frame.minY), ecran))
        } else {
            fin(.ecran(ecran))
        }
    }

    private var zone: NSRect? {
        guard let depart, let arrivee else { return nil }
        return Zone.tracee(de: depart, a: arrivee, dans: bounds)
    }

    override func draw(_ dirtyRect: NSRect) {
        let voile = NSBezierPath(rect: bounds)
        if let zone { voile.append(NSBezierPath(rect: zone)) }
        voile.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.32).setFill()
        voile.fill()
        guard let zone else { return }
        // Presque transparent : une zone tout à fait vide laisserait passer les clics.
        NSColor.black.withAlphaComponent(0.01).setFill()
        zone.fill()
        NSColor.white.setStroke()
        let bord = NSBezierPath(rect: zone.insetBy(dx: -0.75, dy: -0.75))
        bord.lineWidth = 1.5
        bord.stroke()
        dessinerDimensions(de: zone)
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
