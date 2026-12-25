import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private let autorisation = Autorisation()
    private lazy var explication = AutorisationControleur(autorisation: autorisation)
    private lazy var capture: Capture = Capture(
        dossier: modele.dossier, autorisation: autorisation, expliquer: { [weak self] in self?.explication.ouvrir() },
        enregistree: { [weak self] url in
            // Une nouvelle visée a déjà commencé : la carte gênerait.
            guard let self, !capture.enVisee else { return }
            capsule?.annoncer(url)
        }
    )
    private lazy var reglages = ReglagesControleur(miseAJour: miseAJour)
    private var raccourci: Raccourci?
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        capsule = CapsuleControleur(
            modele: modele, miseAJour: miseAJour, autorisation: autorisation,
            capturer: { [weak self] in self?.capturer() },
            reglages: { [weak self] in self?.reglages.ouvrir() },
            occupe: { [weak self] in self?.capture.estAuRepos == false }
        )
        miseAJour.peutRedemarrer = { [weak self] in
            guard let self else { return false }
            return capsule?.estAuRepos == true && !explication.estOuvert && capture.estAuRepos
        }
        raccourci = Raccourci(.capture) { [weak self] in self?.capturer() }
        raccourci?.activer()
        modele.surveiller()
        explication.ouvrirAuPremierLancement()
        miseAJour.demarrer()
    }

    private func capturer() {
        capsule?.fermerPlateau()
        capsule?.fermerCarte()
        capture.viser()
    }
}
