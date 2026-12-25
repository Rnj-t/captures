import AppKit

@MainActor
final class Delegue: NSObject, NSApplicationDelegate {
    private let modele = Modele()
    private var capsule: CapsuleControleur?

    func applicationDidFinishLaunching(_ notification: Notification) {
        capsule = CapsuleControleur(modele: modele)
        modele.surveiller()
    }
}
