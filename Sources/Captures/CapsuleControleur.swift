import AppKit
import CapturesCoeur
import SwiftUI

/// Place la capsule et le plateau à l'écran.
@MainActor
final class CapsuleControleur {
    private let modele: Modele
    private let miseAJour: MiseAJour
    private var capsule: PanneauVerre!
    private var arrivee: ArriveeControleur!
    private var plateau: PlateauControleur!
    private var message: MessageControleur!
    private var apercu: ApercuControleur!
    private let textes = Textes()
    /// Faux tant qu'un message gênerait : plateau, aperçu, carte ou message ouvert, ou capsule en déplacement.
    var estAuRepos: Bool {
        !plateau.estOuvert && !apercu.estOuvert && depart == nil && !arrivee.estOuverte && !message.estOuvert
    }
    private var depart: (souris: NSPoint, origine: NSPoint)?
    private let occupe: () -> Bool
    private var menuOuvert = false
    /// Attente avant la mise au repos.
    private var attente: Task<Void, Never>?
    /// Ajuste la fenêtre au gabarit une fois l'animation finie.
    private var finition: Task<Void, Never>?
    private var approche: Task<Void, Never>?

    init(
        modele: Modele, miseAJour: MiseAJour, autorisation: Autorisation, capturer: @escaping () -> Void,
        reglages: @escaping () -> Void, occupe: @escaping () -> Bool
    ) {
        self.modele = modele
        self.occupe = occupe
        self.miseAJour = miseAJour
        capsule = PanneauVerre(contenu: CapsuleVue(
            modele: modele,
            autorisation: autorisation,
            capturer: capturer,
            reglages: reglages,
            basculer: { [weak self] in self?.basculerPlateau() },
            glisser: { [weak self] in self?.glisser() },
            deposer: { [weak self] in self?.deposer() }
        ), survol: Survol { [weak self] dessus in self?.survoler(dessus) }, tailleFixe: CGSize(
            width: Gabarit.entier.taille.width + 2 * Mesures.ombre, height: Gabarit.entier.taille.height + 2 * Mesures.ombre
        ))
        let termine: () -> Void = { [weak self] in
            self?.attendre()
            self?.miseAJour.annoncerSiPossible()
        }
        message = MessageControleur(
            cadre: { [weak self] taille in self?.cadreMessage(taille) ?? .zero }, termine: termine
        )
        apercu = ApercuControleur(
            textes: textes,
            ecran: { [weak self] in self?.ecran },
            dire: { [weak self] texte in self?.dire(texte) },
            epinglee: { [weak self] url, oui in self?.plateau.epinglee(url, oui) },
            termine: termine
        )
        arrivee = ArriveeControleur(
            coin: { [modele] in modele.coin },
            cadres: { [weak self] taille in self?.cadresCarte(taille) ?? (.zero, .zero) },
            dire: { [weak self] texte, annuler in self?.dire(texte, annuler: annuler) },
            apercevoir: { [weak self, modele] url in self?.apercu.ouvrir(url, dans: modele.dossier) },
            termine: termine
        )
        plateau = PlateauControleur(
            modele: modele,
            textes: textes,
            miseAJour: miseAJour,
            cadres: { [weak self] in
                guard let self else { return (.zero, .zero) }
                return (cadrePlateau, cadrePlateau.union(cadreCapsule))
            },
            dire: { [weak self] texte, annuler in self?.dire(texte, annuler: annuler) },
            reglages: reglages,
            apercevoir: { [weak self] url, fiches in self?.apercu.ouvrir(url, parmi: fiches) },
            termine: termine
        )
        ranger(anime: false)
        capsule.orderFrontRegardless()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.apercu.fermer() // Il occupe tout l'écran, qui vient de changer.
                self?.ranger(anime: false)
            }
        }
        for (nom, ouvert) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            NotificationCenter.default.addObserver(forName: nom, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.menuOuvert = ouvert
                    if ouvert { self?.fermerCarte() }
                    if !ouvert { self?.attendre() }
                }
            }
        }
        modele.transition = { [weak self] changement in
            guard let self else { return changement() }
            // Une capture arrive ou disparaît : la capsule se montre en entier.
            changer {
                changement()
                self.modele.reduite = false
            }
            attendre()
        }
        attendre()
    }

    // MARK: Repos

    private static let delaiRepos = Duration.seconds(4)
    /// Ralentit l'animation pour un essai, et la joue même si le Mac demande de réduire les animations.
    private static let lenteur = UserDefaults.standard.double(forKey: "essaiLenteur")
    /// La même dans les deux sens : l'ouverture est l'inverse de la fermeture.
    private static let dureeRepos = 0.42 * max(1, lenteur)

    private var sourisDessus: Bool { cadreCapsule.contains(NSEvent.mouseLocation) }

    /// (Re)lance l'attente avant de réduire la capsule, quand ce n'est pas le pointeur qui la quitte.
    private func attendre() {
        attente?.cancel()
        attente = Task { [weak self] in
            try? await Task.sleep(for: Self.delaiRepos)
            guard !Task.isCancelled else { return }
            self?.seReposer()
        }
    }

    private func seReposer() {
        // La fermeture du plateau, du menu, de la carte ou du message et la fin d'un déplacement relancent l'attente.
        // Avec VoiceOver, le bouton de capture doit rester atteignable.
        guard !modele.reduite, estAuRepos, !menuOuvert,
              !NSWorkspace.shared.isVoiceOverEnabled else { return }
        guard !sourisDessus, !occupe() else { return attendre() }
        changer { self.modele.reduite = true }
    }

    private func reveiller() {
        if modele.reduite { changer { self.modele.reduite = false } }
        attendre()
    }

    private func survoler(_ dessus: Bool) {
        approche?.cancel()
        guard dessus else {
            // Le pointeur s'en va : repos immédiat. L'attente sert si une carte ou une visée l'empêche encore.
            attendre()
            return seReposer()
        }
        // Un pointeur qui ne fait que passer ne réveille pas la capsule.
        approche = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, depart == nil, sourisDessus else { return }
            reveiller()
        }
    }

    /// Change de gabarit : la fenêtre prend d'abord toute la place, le verre s'anime dedans, ancré à son coin,
    /// puis elle se resserre pour laisser passer les clics autour.
    private func changer(_ changement: @MainActor () -> Void) {
        finition?.cancel()
        guard depart == nil else { return changement() } // Rangée à la fin du déplacement.
        guard Self.lenteur > 0 || !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            changement()
            return ranger(anime: false)
        }
        deplacer(capsule, vers: cadre(Gabarit.entier.taille), anime: false)
        withAnimation(.snappy(duration: Self.dureeRepos)) { changement() }
        message.replacer(anime: true) // La capsule change de largeur : le message la suit.
        finition = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.dureeRepos + 0.25))
            guard !Task.isCancelled, let self, depart == nil else { return }
            ranger(anime: false)
        }
    }

    // MARK: Position

    private var ecran: NSScreen? { capsule.screen ?? NSScreen.main ?? NSScreen.screens.first }

    private var zone: NSRect { ecran?.visibleFrame ?? .zero }

    /// Cadre visible de la capsule une fois rangée, sans le bord réservé à l'ombre.
    private var cadreCapsule: NSRect {
        cadre(modele.gabarit.taille)
    }

    private func cadre(_ taille: CGSize) -> NSRect {
        modele.coin.cadre(taille: taille, dans: zone, marge: Mesures.marge)
    }

    private func ranger(anime: Bool) {
        deplacer(capsule, vers: cadreCapsule, anime: anime)
        plateau.replacer()
        arrivee.replacer()
        message.replacer(anime: anime)
    }

    private func deplacer(_ panneau: NSPanel, vers cadre: NSRect, anime: Bool) {
        capsule.ancrer(modele.coin)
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
        fermerCarte()
        // Position réelle de la souris : celle du geste bouge avec la fenêtre.
        let souris = NSEvent.mouseLocation
        let debut = depart ?? (souris, capsule.frame.origin)
        depart = debut
        capsule.setFrameOrigin(NSPoint(
            x: debut.origine.x + souris.x - debut.souris.x,
            y: debut.origine.y + souris.y - debut.souris.y
        ))
        message.replacer(anime: false)
    }

    private func deposer() {
        depart = nil
        finition?.cancel()
        let centre = NSPoint(x: capsule.frame.midX, y: capsule.frame.midY)
        modele.coin = .plusProche(de: centre, dans: zone)
        ranger(anime: true)
        attendre()
        miseAJour.annoncerSiPossible()
    }

    /// Fait disparaître toute l'interface, avant la désinstallation.
    func retirer() {
        fermerPlateau()
        fermerCarte()
        capsule.orderOut(nil)
    }

    // MARK: Carte d'arrivée et messages

    /// Montre la capture qui vient d'être enregistrée.
    func annoncer(_ url: URL, copiee: Bool) {
        guard !plateau.estOuvert, !apercu.estOuvert, depart == nil else { return }
        arrivee.montrer(url, copiee: copiee) { [weak self] in
            self?.reveiller()
            // La carte sort de derrière la capsule, qui reste cliquable.
            return { self?.capsule.orderFrontRegardless() }
        }
    }

    /// Montre les images reçues par AirDrop. Le plateau ou l'aperçu ouvert laisse place à un simple message.
    func annoncer(_ recues: [AirDrop.Recue]) {
        guard !plateau.estOuvert, !apercu.estOuvert, depart == nil else {
            return dire(recues.count > 1 ? "\(recues.count) images reçues par AirDrop" : "Image reçue par AirDrop") { [weak self] in
                self?.dire(ArriveeControleur.rendre(recues))
            }
        }
        arrivee.montrer(recues) { [weak self] in
            self?.reveiller()
            return { self?.capsule.orderFrontRegardless() }
        }
    }

    func fermerCarte() { arrivee.fermer() }

    func dire(_ texte: String, annuler: (() -> Void)? = nil) {
        dire(texte, action: annuler.map { ActionMessage(nom: "Annuler", faire: $0) })
    }

    func dire(_ texte: String, action: ActionMessage?) {
        reveiller()
        message.dire(texte, action: action)
        // Pendant l'aperçu, la capsule reste sous le voile.
        if !apercu.estOuvert { capsule.orderFrontRegardless() }
    }

    /// Cadre de la carte, et le même étendu jusqu'à la capsule, pour l'animer.
    private func cadresCarte(_ taille: CGSize) -> (carte: NSRect, etendu: NSRect) {
        let carte = modele.coin.cadrePlateau(
            taille: taille, capsule: cadreCapsule, dans: zone, ecart: Mesures.ecart, marge: Mesures.marge
        )
        return (carte, carte.union(cadreCapsule))
    }

    private func cadreMessage(_ taille: CGSize) -> NSRect {
        // Pendant un déplacement, le message suit la capsule sous le pointeur.
        let reel = capsule.frame.insetBy(dx: Mesures.ombre, dy: Mesures.ombre)
        return modele.coin.cadreMessage(taille: taille, capsule: depart == nil ? cadreCapsule : reel, ecart: Mesures.ecart)
    }

    // MARK: Plateau

    private var cadrePlateau: NSRect {
        modele.coin.cadrePlateau(
            taille: Mesures.plateau, capsule: cadreCapsule, dans: zone,
            ecart: Mesures.ecart, marge: Mesures.marge
        )
    }

    private func basculerPlateau() {
        guard !plateau.estOuvert else { return fermerPlateau() }
        fermerCarte()
        reveiller()
        plateau.ouvrir()
        // Le plateau sort de derrière la capsule, qui reste cliquable.
        capsule.orderFrontRegardless()
    }

    /// Ferme aussi l'aperçu, ouvert au-dessus.
    func fermerPlateau() {
        apercu.fermer()
        plateau.fermer()
    }
}
