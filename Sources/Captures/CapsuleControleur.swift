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
    private let occupe: () -> Bool
    private var menuOuvert = false
    /// Attente avant la mise au repos.
    private var attente: Task<Void, Never>?
    /// Ajuste la fenêtre au gabarit une fois l'animation finie.
    private var finition: Task<Void, Never>?
    private var approche: Task<Void, Never>?

    init(modele: Modele, miseAJour: MiseAJour, autorisation: Autorisation, capturer: @escaping () -> Void, occupe: @escaping () -> Bool) {
        self.modele = modele
        self.occupe = occupe
        self.miseAJour = miseAJour
        capsule = PanneauVerre(contenu: CapsuleVue(
            modele: modele,
            miseAJour: miseAJour,
            autorisation: autorisation,
            capturer: capturer,
            basculer: { [weak self] in self?.basculerPlateau() },
            glisser: { [weak self] in self?.glisser() },
            deposer: { [weak self] in self?.deposer() }
        ), survol: Survol { [weak self] dessus in self?.survoler(dessus) })
        ranger(anime: false)
        capsule.orderFrontRegardless()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.ranger(anime: false) }
        }
        for (nom, ouvert) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            NotificationCenter.default.addObserver(forName: nom, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.menuOuvert = ouvert
                    if !ouvert { self?.attendre() }
                }
            }
        }
        modele.transition = { [weak self] changement in
            guard let self else { return changement() }
            // Une capture arrive ou disparaît : la capsule se montre en entier.
            changer(duree: 0.42) {
                changement()
                self.modele.reduite = false
            }
            attendre()
        }
        attendre()
    }

    // MARK: Repos

    private static let delaiRepos = Duration.seconds(4)

    private var sourisDessus: Bool { cadreCapsule.contains(NSEvent.mouseLocation) }

    /// (Re)lance l'attente avant de réduire la capsule.
    private func attendre() {
        attente?.cancel()
        attente = Task { [weak self] in
            try? await Task.sleep(for: Self.delaiRepos)
            guard !Task.isCancelled else { return }
            self?.seReposer()
        }
    }

    private func seReposer() {
        // La fermeture du plateau ou du menu et la fin d'un déplacement relancent l'attente.
        // Avec VoiceOver, le bouton de capture doit rester atteignable.
        guard !modele.reduite, plateau == nil, depart == nil, !menuOuvert,
              !NSWorkspace.shared.isVoiceOverEnabled else { return }
        guard !sourisDessus, !occupe() else { return attendre() }
        changer(duree: 0.42) { self.modele.reduite = true }
    }

    private func reveiller() {
        if modele.reduite { changer(duree: 0.25) { self.modele.reduite = false } }
        attendre()
    }

    private func survoler(_ dessus: Bool) {
        approche?.cancel()
        guard dessus else { return attendre() }
        // Un pointeur qui ne fait que passer ne réveille pas la capsule.
        approche = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, depart == nil, sourisDessus else { return }
            reveiller()
        }
    }

    /// Change de gabarit : la fenêtre prend d'abord toute la place, le verre s'anime dedans,
    /// puis elle se resserre pour laisser passer les clics autour.
    private func changer(duree: Double, _ changement: @MainActor () -> Void) {
        finition?.cancel()
        guard depart == nil else { return changement() } // Rangée à la fin du déplacement.
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            changement()
            return ranger(anime: false)
        }
        deplacer(capsule, vers: cadre(Gabarit.entier.taille), anime: false)
        withAnimation(.snappy(duration: duree)) { changement() }
        finition = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duree + 0.25))
            guard !Task.isCancelled, let self, depart == nil else { return }
            ranger(anime: false)
        }
    }

    // MARK: Position

    private var zone: NSRect {
        (capsule.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? .zero
    }

    /// Cadre visible de la capsule une fois rangée, sans le bord réservé à l'ombre.
    private var cadreCapsule: NSRect {
        cadre(modele.gabarit.taille)
    }

    private func cadre(_ taille: CGSize) -> NSRect {
        modele.coin.cadre(taille: taille, dans: zone, marge: Mesures.marge)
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
        finition?.cancel()
        let centre = NSPoint(x: capsule.frame.midX, y: capsule.frame.midY)
        modele.coin = .plusProche(de: centre, dans: zone)
        ranger(anime: true)
        attendre()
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
        reveiller()
        let nouveau = PanneauVerre(contenu: PlateauVue(modele: modele))
        plateau = nouveau
        modele.plateauOuvert = true
        deplacer(nouveau, vers: cadrePlateau, anime: false)
        nouveau.orderFrontRegardless()
    }

    func fermerPlateau() {
        guard plateau != nil else { return }
        plateau?.close()
        plateau = nil // Fermé, le plateau n'occupe plus de mémoire.
        modele.plateauOuvert = false
        attendre()
    }
}
