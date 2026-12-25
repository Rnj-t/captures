import AppKit
import CapturesCoeur
import SwiftUI

/// Place la capsule et le plateau à l'écran.
@MainActor
final class CapsuleControleur {
    private let modele: Modele
    private let miseAJour: MiseAJour
    private var capsule: PanneauVerre!
    /// Faux tant qu'un redémarrage gênerait : plateau ouvert ou capsule en déplacement.
    var estAuRepos: Bool { plateau == nil && depart == nil }
    private var plateau: PanneauVerre?
    private var depart: (souris: NSPoint, origine: NSPoint)?

    init(modele: Modele, miseAJour: MiseAJour, autorisation: Autorisation, capturer: @escaping () -> Void) {
        self.modele = modele
        self.miseAJour = miseAJour
        capsule = PanneauVerre(contenu: CapsuleVue(
            modele: modele,
            miseAJour: miseAJour,
            autorisation: autorisation,
            capturer: capturer,
            basculer: { [weak self] in self?.basculerPlateau() },
            glisser: { [weak self] in self?.glisser() },
            deposer: { [weak self] in self?.deposer() }
        ))
        ranger(anime: false)
        capsule.orderFrontRegardless()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.ranger(anime: false) }
        }
    }

    // MARK: Position

    private var zone: NSRect {
        (capsule.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? .zero
    }

    /// Cadre visible de la capsule une fois rangée, sans le bord réservé à l'ombre.
    private var cadreCapsule: NSRect {
        modele.coin.cadre(taille: Mesures.capsule, dans: zone, marge: Mesures.marge)
    }

    private func ranger(anime: Bool) {
        deplacer(capsule, vers: cadreCapsule, anime: anime)
        if let plateau { deplacer(plateau, vers: cadrePlateau, anime: false) }
    }

    private func deplacer(_ panneau: NSPanel, vers cadre: NSRect, anime: Bool) {
        let cible = cadre.insetBy(dx: -Mesures.ombre, dy: -Mesures.ombre)
        guard anime, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            return panneau.setFrame(cible, display: true)
        }
        NSAnimationContext.runAnimationGroup { contexte in
            contexte.duration = 0.32
            contexte.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            panneau.animator().setFrame(cible, display: true)
        }
    }

    // MARK: Glisser

    private func glisser() {
        fermerPlateau()
        // Position réelle de la souris : celle du geste bouge avec la fenêtre.
        let souris = NSEvent.mouseLocation
        let debut = depart ?? (souris, capsule.frame.origin)
        depart = debut
        capsule.setFrameOrigin(NSPoint(
            x: debut.origine.x + souris.x - debut.souris.x,
            y: debut.origine.y + souris.y - debut.souris.y
        ))
    }

    private func deposer() {
        depart = nil
        let centre = NSPoint(x: capsule.frame.midX, y: capsule.frame.midY)
        modele.coin = .plusProche(de: centre, dans: zone)
        ranger(anime: true)
        miseAJour.installerSiPossible()
    }

    // MARK: Plateau

    private var cadrePlateau: NSRect {
        modele.coin.cadrePlateau(
            taille: Mesures.plateau, capsule: cadreCapsule, dans: zone,
            ecart: Mesures.ecart, marge: Mesures.marge
        )
    }

    private func basculerPlateau() {
        if plateau != nil {
            fermerPlateau()
            return miseAJour.installerSiPossible()
        }
        let nouveau = PanneauVerre(contenu: PlateauVue(modele: modele))
        plateau = nouveau
        modele.plateauOuvert = true
        deplacer(nouveau, vers: cadrePlateau, anime: false)
        nouveau.orderFrontRegardless()
    }

    private func fermerPlateau() {
        plateau?.close()
        plateau = nil // Fermé, le plateau n'occupe plus de mémoire.
        modele.plateauOuvert = false
    }
}
