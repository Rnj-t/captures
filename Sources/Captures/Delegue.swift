import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private let autorisation = Autorisation()
    private lazy var explication = AutorisationControleur(autorisation: autorisation)
    private let reception = Reception()
    private lazy var activation: ActivationControleur = ActivationControleur(reception: reception) { [weak self] in
        self?.explication.ouvrirAuPremierLancement()
    }
    private lazy var premierLancement: PremierLancementControleur = PremierLancementControleur(modele: modele) { [weak self] in
        guard let self else { return }
        activation.ouvrir(dejaUtilisee: autorisation.dejaExpliquee)
    }
    private lazy var capture: Capture = Capture(
        dossier: { [modele] in modele.dossier }, autorisation: autorisation, expliquer: { [weak self] in self?.expliquer() },
        enregistree: { @MainActor [weak self] url in
            guard let self else { return }
            var copiee = false
            if Preferences.partagees.copieAutomatique {
                do {
                    try await PressePapiers.copier([url])
                    copiee = true
                } catch { journaliser("copie automatique", error) }
            }
            // Une nouvelle visée a déjà commencé, ou l'app se ferme : la carte gênerait.
            guard !capture.enVisee, !capture.seFerme else { return }
            capsule?.annoncer(url, copiee: copiee)
        }
    )
    private lazy var reglages: ReglagesControleur = ReglagesControleur(
        modele: modele, miseAJour: miseAJour, raccourci: raccourci, reception: reception,
        montrerDeploiement: { [weak self] in self?.capsule?.montrerOptions() },
        desinstaller: { [weak self] in self?.desinstallation.ouvrir() }
    )
    private lazy var desinstallation: DesinstallationControleur = DesinstallationControleur(modele: modele) { [weak self] in
        self?.raccourci.desactiver()
        self?.miseAJour.arreter()
        self?.reception.arreter()
        self?.capsule?.retirer()
    }
    private lazy var raccourci: Raccourci = Raccourci(.capture, combinaison: Preferences.partagees.raccourci) { [weak self] in
        self?.capturer(.zone)
    }
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.partagees.apparence.appliquer()
        capsule = CapsuleControleur(
            modele: modele, miseAJour: miseAJour, autorisation: autorisation,
            capturer: { [weak self] type in self?.capturer(type) },
            reglages: { [weak self] in self?.reglages.ouvrir() },
            occupe: { [weak self] in self?.capture.estAuRepos == false }
        )
        miseAJour.peutAnnoncer = { [weak self] in
            guard let self else { return false }
            return capsule?.estAuRepos == true && !explication.estOuvert && !activation.estOuvert && !premierLancement.estOuvert
                && capture.estAuRepos && !reglages.estOccupe && !desinstallation.estOuverte
        }
        miseAJour.peutRelancer = { [weak self] in
            guard let self else { return false }
            return capture.estAuRepos && !reception.enCours && !modele.enDeplacement && !desinstallation.estOuverte
        }
        miseAJour.annoncer = { [weak self] annonce in
            self?.capsule?.dire(annonce.texte, action: ActionMessage(nom: annonce.bouton, duree: .seconds(10)) {
                self?.reglages.ouvrir(annonce.feuille)
            })
        }
        miseAJour.avantRelance = { [weak self] in self?.reglages.laisserQuitter() }
        autorisation.retablie = { [weak self] annoncer in self?.accesRendu(annoncer: annoncer) }
        raccourci.activer()
        modele.avantChangement = { [weak self] in
            self?.capsule?.fermerPlateau()
            self?.capsule?.fermerCarte()
        }
        modele.disqueParti = { [weak self] in
            self?.capsule?.dire("Disque débranché : captures en attente dans Images")
        }
        reception.destination = { [modele] in modele.dossier }
        reception.peutRanger = { [weak self] in
            guard let self else { return false }
            return !modele.enDeplacement && capture.estAuRepos && !desinstallation.estOuverte
        }
        reception.annoncer = { [weak self] recues in self?.capsule?.annoncer(recues) }
        reception.echouer = { [weak self] in self?.capsule?.dire("Images AirDrop restées dans Téléchargements") }
        modele.actualiser()
        Task { await reception.demarrer() }
        premierLancement.ouvrir(dejaUtilisee: autorisation.dejaExpliquee)
        miseAJour.demarrer()
        if autorisation.accordee { accesRendu(annoncer: true) } // Rendu pendant que l'app était fermée.
    }

    private func expliquer() {
        if autorisation.estCoupee { capsule?.montrerAccesCoupe() } else { explication.ouvrir() }
    }

    private func accesRendu(annoncer: Bool) {
        explication.fermer()
        capsule?.fermerAccesCoupe()
        if autorisation.confirmerRetour(), annoncer { capsule?.dire("Accès rétabli, vous pouvez capturer") }
    }

    /// Une capture en cours d'enregistrement est terminée avant la fermeture.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        capture.finirAvant { sender.reply(toApplicationShouldTerminate: true) } ? .terminateLater : .terminateNow
    }

    private func capturer(_ type: TypeCapture) {
        guard !desinstallation.estOuverte else { return }
        capsule?.fermerPlateau()
        // Accès coupé : sa carte, si elle est ouverte, ne doit pas se fermer pour se rouvrir.
        if !autorisation.estCoupee { capsule?.fermerCarte() }
        capture.capturer(type)
    }
}
