import CapturesCoeur
import Foundation
import Observation

/// État affiché par la capsule. Le dossier est suivi par événements, sans minuteur.
@MainActor
@Observable
final class Modele {
    private(set) var nombre = 0
    private(set) var vignettes: [Vignette] = []
    var plateauOuvert = false
    /// Augmente à chaque changement du dossier.
    private(set) var revision = 0
    /// Vrai quand la capsule n'est plus qu'une pastille.
    var reduite = false
    var gabarit: Gabarit { Gabarit(nombre: nombre, reduite: reduite) }
    /// Entoure un changement de nombre : la capsule prépare sa fenêtre et l'anime.
    @ObservationIgnored var transition: @MainActor (@MainActor () -> Void) -> Void = { $0() }
    var coin: Coin {
        didSet { UserDefaults.standard.set(coin.rawValue, forKey: "coin") }
    }

    private(set) var dossier: URL
    /// Vrai pendant que les captures changent de dossier : l'app ne doit pas redémarrer.
    private(set) var enDeplacement = false
    @ObservationIgnored private var source: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var lecture: Task<Void, Never>?

    init() {
        let reglages = UserDefaults.standard
        coin = reglages.string(forKey: "coin").flatMap(Coin.init) ?? .basDroite
        // Au départ : Images/Captures.
        dossier = reglages.string(forKey: "dossier").map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? .picturesDirectory.appending(path: "Captures", directoryHint: .isDirectory)
    }

    /// Les prochaines captures vont dans ce dossier. Renvoie le nombre d'images qui n'ont pas pu être déplacées.
    func changer(dossier nouveau: URL, deplacer: Bool) async throws -> Int {
        guard !enDeplacement else { return 0 }
        try FileManager.default.createDirectory(at: nouveau, withIntermediateDirectories: true)
        guard FileManager.default.isWritableFile(atPath: nouveau.path(percentEncoded: false)) else {
            throw CocoaError(.fileWriteNoPermission)
        }
        let ancien = dossier
        dossier = nouveau
        UserDefaults.standard.set(nouveau.path(percentEncoded: false), forKey: "dossier")
        enDeplacement = true
        let restees = deplacer ? await Self.deplacer(de: ancien, vers: nouveau) : 0
        enDeplacement = false
        surveiller()
        return restees
    }

    @concurrent
    private nonisolated static func deplacer(de ancien: URL, vers nouveau: URL) async -> Int {
        Emplacement.deplacer(de: ancien, vers: nouveau)
    }

    func surveiller() {
        // Le compte est refait une seule fois, quand toutes les images sont arrivées.
        guard !enDeplacement else { return }
        source?.cancel()
        source = nil
        // Tant que le dossier n'existe pas, on attend sa création dans le dossier parent.
        var descripteur = open(dossier.path(percentEncoded: false), O_EVTONLY)
        if descripteur < 0 {
            descripteur = open(dossier.deletingLastPathComponent().path(percentEncoded: false), O_EVTONLY)
        }
        if descripteur >= 0 {
            let fichier = descripteur
            let nouvelle = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fichier, eventMask: [.write, .delete, .rename], queue: .main
            )
            nouvelle.setEventHandler { [weak self] in
                MainActor.assumeIsolated { self?.surveiller() }
            }
            nouvelle.setCancelHandler { close(fichier) }
            nouvelle.resume()
            source = nouvelle
        }
        relire()
    }

    private func relire() {
        revision += 1
        lecture?.cancel()
        lecture = Task { [dossier] in
            let (inventaire, vignettes) = await Self.charger(dossier)
            guard !Task.isCancelled else { return }
            guard inventaire.nombre != nombre else { return self.vignettes = vignettes }
            transition {
                self.nombre = inventaire.nombre
                self.vignettes = vignettes
            }
        }
    }

    @concurrent
    private nonisolated static func charger(_ dossier: URL) async -> (Inventaire, [Vignette]) {
        let inventaire = Inventaire.lire(dossier)
        return (inventaire, inventaire.recentes.compactMap { Vignette($0, cote: 96) })
    }
}
