import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private let autorisation = Autorisation()
    private lazy var explication = AutorisationControleur(autorisation: autorisation)
    private lazy var premierLancement = PremierLancementControleur(modele: modele) { [weak self] in
        self?.explication.ouvrirAuPremierLancement()
    }
    private lazy var capture: Capture = Capture(
        dossier: { [modele] in modele.dossier }, autorisation: autorisation, expliquer: { [weak self] in self?.explication.ouvrir() },
        enregistree: { @MainActor [weak self] url in
            guard let self else { return }
            var copiee = false
            if Preferences.partagees.copieAutomatique {
                do {
                    try await PressePapiers.copier([url])
                    copiee = true
                } catch { journaliser("copie automatique", error) }
            }
            // Une nouvelle visée a déjà commencé : la carte gênerait.
            guard !capture.enVisee else { return }
            capsule?.annoncer(url, copiee: copiee)
        }
    )
    private lazy var reglages: ReglagesControleur = ReglagesControleur(
        modele: modele, miseAJour: miseAJour, raccourci: raccourci,
        desinstaller: { [weak self] in self?.desinstallation.ouvrir() }
    )
    private lazy var desinstallation: DesinstallationControleur = DesinstallationControleur(modele: modele) { [weak self] in
        self?.raccourci.desactiver()
        self?.miseAJour.arreter()
        self?.capsule?.retirer()
    }
    private lazy var raccourci: Raccourci = Raccourci(.capture, combinaison: Preferences.partagees.raccourci) { [weak self] in
        self?.capturer()
    }
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.partagees.apparence.appliquer()
        capsule = CapsuleControleur(
            modele: modele, miseAJour: miseAJour, autorisation: autorisation,
            capturer: { [weak self] in self?.capturer() },
            reglages: { [weak self] in self?.reglages.ouvrir() },
            occupe: { [weak self] in self?.capture.estAuRepos == false }
        )
        miseAJour.peutRedemarrer = { [weak self] in
            guard let self else { return false }
            return capsule?.estAuRepos == true && !explication.estOuvert && !premierLancement.estOuvert && capture.estAuRepos
                && !modele.enDeplacement && !reglages.estOccupe && !desinstallation.estOuverte
        }
        raccourci.activer()
        modele.avantChangement = { [weak self] in
            self?.capsule?.fermerPlateau()
            self?.capsule?.fermerCarte()
        }
        modele.disqueParti = { [weak self] in
            self?.capsule?.dire("Disque débranché : captures en attente dans Images")
        }
        modele.actualiser()
        premierLancement.ouvrir(dejaUtilisee: autorisation.dejaExpliquee)
        miseAJour.demarrer()
    }

    private func capturer() {
        guard !desinstallation.estOuverte else { return }
        capsule?.fermerPlateau()
        capsule?.fermerCarte()
        capture.viser()
    }
}
