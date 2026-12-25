import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private let autorisation = Autorisation()
    private lazy var explication = AutorisationControleur(autorisation: autorisation)
    private lazy var capture = Capture(
        dossier: modele.dossier, autorisation: autorisation, expliquer: { [weak self] in self?.explication.ouvrir() }
    )
    private var raccourci: Raccourci?
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        capsule = CapsuleControleur(
            modele: modele, miseAJour: miseAJour, autorisation: autorisation,
            capturer: { [weak self] in self?.capturer() },
            occupe: { [weak self] in self?.capture.estAuRepos == false }
        )
        miseAJour.peutRedemarrer = { [weak self] in
            guard let self else { return false }
            return capsule?.estAuRepos == true && !explication.estOuvert && capture.estAuRepos
        }
        raccourci = Raccourci { [weak self] in self?.capturer() }
        modele.surveiller()
        explication.ouvrirAuPremierLancement()
        miseAJour.demarrer()
    }

    private func capturer() {
        capsule?.fermerPlateau()
        capture.viser()
    }
}
