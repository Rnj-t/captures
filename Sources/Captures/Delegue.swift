import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private let autorisation = Autorisation()
    private lazy var explication = AutorisationControleur(autorisation: autorisation)
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        capsule = CapsuleControleur(
            modele: modele, miseAJour: miseAJour, autorisation: autorisation,
            capturer: { [weak self] in self?.capturer() }
        )
        miseAJour.peutRedemarrer = { [weak self] in
            guard let self else { return false }
            return capsule?.estAuRepos == true && !explication.estOuvert
        }
        modele.surveiller()
        explication.ouvrirAuPremierLancement()
        miseAJour.demarrer()
    }

    private func capturer() {
        autorisation.verifier()
        // La capture elle-même arrive avec CAP-4.
        if !autorisation.accordee { explication.ouvrir() }
    }
}
