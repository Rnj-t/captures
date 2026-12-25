import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private let miseAJour = MiseAJour()
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        capsule = CapsuleControleur(modele: modele, miseAJour: miseAJour)
        modele.surveiller()
        miseAJour.demarrer()
    }
}
