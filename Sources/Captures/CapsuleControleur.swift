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
    private var acces: AccesCoupeControleur!
    private var plateau: PlateauControleur!
    private var message: MessageControleur!
    private var apercu: ApercuControleur!
    private var options: OptionsControleur!
    private let autorisation: Autorisation
    private let textes = Textes()
    /// Faux tant qu'un message gênerait : plateau, aperçu, carte ou message ouvert, ou capsule en déplacement.
    var estAuRepos: Bool {
        !plateau.estOuvert && !apercu.estOuvert && depart == nil && !arrivee.estOuverte && !acces.estOuverte && !message.estOuvert && !options.estOuvert
    }
    private var depart: (souris: NSPoint, origine: NSPoint)?
    private let occupe: () -> Bool
    private var menuOuvert = false
    /// Attente avant la mise au repos.
    private var attente: Task<Void, Never>?
    /// Ajuste la fenêtre au gabarit une fois l'animation finie.
    private var finition: Task<Void, Never>?
    private var approche: Task<Void, Never>?
    /// Suit le pointeur tant qu'il est sur la capsule ou sur les options.
    private var suivi: Task<Void, Never>?
    /// Jusque-là, les options restent ouvertes même sans le pointeur.
    private var retenues = ContinuousClock.now

    init(
        modele: Modele, miseAJour: MiseAJour, autorisation: Autorisation, capturer: @escaping (TypeCapture) -> Void,
        reglages: @escaping () -> Void, occupe: @escaping () -> Bool
    ) {
        self.modele = modele
        self.occupe = occupe
        self.autorisation = autorisation
        self.miseAJour = miseAJour
        let lancer: (TypeCapture) -> Void = { [weak self] type in
            self?.options.fermer(anime: false) // Le voile de la visée ne doit pas les montrer.
            capturer(type)
        }
        let lancerEcran: () -> Void = { [weak self] in
            guard let self else { return }
            // Un seul moniteur : rien à demander. `lancer` explique aussi l'autorisation manquante.
            guard NSScreen.screens.count > 1, autorisation.accordee else {
                if let ecran { lancer(.ecran(ecran)) }
                return
            }
            demanderEcran { lancer(.ecran($0)) }
        }
        options = OptionsControleur(modele: modele, ecran: lancerEcran, fenetre: { lancer(.fenetre) }, zone: { lancer(.zone) })
        capsule = PanneauVerre(contenu: CapsuleVue(
            modele: modele,
            autorisation: autorisation,
            capturer: { lancer(.zone) },
            capturerEcran: lancerEcran,
            capturerFenetre: { lancer(.fenetre) },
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
        acces = AccesCoupeControleur(
            autorisation: autorisation,
            coin: { [modele] in modele.coin },
            cadres: { [weak self] taille in self?.cadresCarte(taille) ?? (.zero, .zero) },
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
                self?.options.fermer(anime: false)
                self?.apercu.fermer() // Il occupe tout l'écran, qui vient de changer.
                self?.ranger(anime: false)
            }
        }
        for (nom, ouvert) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            NotificationCenter.default.addObserver(forName: nom, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.menuOuvert = ouvert
                    if ouvert {
                        self?.fermerCarte()
                        self?.options.fermer()
                    }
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
            autorisation.verifier()
            reveiller()
            suivrePointeur()
        }
    }

    // MARK: Types de capture

    private var cadreBouton: NSRect { modele.coin.cadreBouton(largeur: modele.gabarit.bouton, capsule: cadreCapsule) }

    /// Le plateau garde sa sélection : seul un clic sur + le ferme, pas un simple survol.
    private var optionsPossibles: Bool {
        autorisation.accordee && !modele.reduite && !plateau.estOuvert && !apercu.estOuvert && depart == nil && !menuOuvert && !occupe()
    }

    /// Ouvre les options quand le pointeur s'arrête sur +, et les referme quand il est parti.
    /// La boucle ne tourne que pendant ce temps : elle ne coûte rien au repos.
    private func suivrePointeur() {
        guard suivi == nil else { return }
        suivi = Task { [weak self] in
            var arrive: ContinuousClock.Instant?, parti: ContinuousClock.Instant?
            while self?.suivre(&arrive, &parti) == true { try? await Task.sleep(for: .milliseconds(40)) }
            guard let self else { return }
            suivi = nil
            attendre()
            seReposer()
            miseAJour.annoncerSiPossible() // Les options ouvertes la retenaient.
        }
    }

    /// Renvoie faux quand il n'y a plus rien à suivre.
    private func suivre(_ arrive: inout ContinuousClock.Instant?, _ parti: inout ContinuousClock.Instant?) -> Bool {
        let souris = NSEvent.mouseLocation, maintenant = ContinuousClock.now
        if options.estOuvert {
            arrive = nil
            if !optionsPossibles {
                options.fermer()
            } else if maintenant < retenues || NSWorkspace.shared.isVoiceOverEnabled || options.cadre.union(cadreBouton).contains(souris) {
                parti = nil
            } else {
                let depuis = parti ?? maintenant
                parti = depuis
                if maintenant - depuis >= .milliseconds(350) { options.fermer() }
            }
            return true
        }
        parti = nil
        guard sourisDessus, !occupe() else { return false }
        guard optionsPossibles, cadreBouton.contains(souris) else {
            arrive = nil
            return true
        }
        let depuis = arrive ?? maintenant
        arrive = depuis
        if maintenant - depuis >= .milliseconds(150) { ouvrirOptions() }
        return true
    }

    private func ouvrirOptions() {
        fermerCarte()
        options.ouvrir(Preferences.partagees.deploiement, bouton: cadreBouton)
    }

    private func demanderEcran(_ capturer: @escaping (NSScreen) -> Void) {
        fermerCarte()
        fermerPlateau() // Seul VoiceOver peut arriver ici avec le plateau ouvert.
        reveiller()
        options.demanderEcran(bouton: cadreBouton, capturer: capturer)
        suivrePointeur()
    }

    /// Développe le bouton un instant, pour montrer la disposition qui vient d'être choisie.
    func montrerOptions() {
        options.fermer(anime: false)
        let endormie = modele.reduite
        reveiller()
        Task { [weak self] in
            if endormie { try? await Task.sleep(for: .milliseconds(500)) } // Le temps que le bouton sorte.
            guard let self, optionsPossibles, !options.estOuvert else { return }
            retenues = .now + .milliseconds(1800)
            ouvrirOptions()
            suivrePointeur()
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
        acces.replacer()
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
        options.fermer(anime: false)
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
        let coin = Coin.plusProche(de: centre, dans: zone)
        // D'un côté à l'autre de l'écran, le bouton change de côté : il glisse au lieu de sauter.
        withAnimation(Passage.sansMouvement ? nil : .snappy(duration: 0.32)) { modele.coin = coin }
        ranger(anime: true)
        attendre()
        miseAJour.annoncerSiPossible()
    }

    /// Fait disparaître toute l'interface, avant la désinstallation.
    func retirer() {
        options.fermer(anime: false)
        fermerPlateau()
        fermerCarte()
        capsule.orderOut(nil)
    }

    // MARK: Carte d'arrivée et messages

    /// Montre la capture qui vient d'être enregistrée.
    func annoncer(_ url: URL, copiee: Bool) {
        guard !plateau.estOuvert, !apercu.estOuvert, depart == nil else { return }
        acces.fermer()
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
        acces.fermer()
        arrivee.montrer(recues) { [weak self] in
            self?.reveiller()
            return { self?.capsule.orderFrontRegardless() }
        }
    }

    func fermerCarte() {
        arrivee.fermer()
        acces.fermer()
    }

    /// Propose de rétablir l'accès à l'écran. La carte déjà ouverte reste telle quelle.
    func montrerAccesCoupe() {
        fermerPlateau()
        arrivee.fermer()
        reveiller()
        acces.ouvrir()
        capsule.orderFrontRegardless()
    }

    func fermerAccesCoupe() { acces.fermer() }

    func dire(_ texte: String, annuler: (() -> Void)? = nil) {
        dire(texte, action: annuler.map { ActionMessage(nom: "Annuler", faire: $0) })
    }

    func dire(_ texte: String, action: ActionMessage?) {
        options.fermer()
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
        options.fermer()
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
